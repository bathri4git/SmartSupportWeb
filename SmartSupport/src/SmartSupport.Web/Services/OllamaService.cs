using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Extensions.Options;
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public sealed class OllamaService : IOllamaService
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNameCaseInsensitive = true
    };

    private readonly IHttpClientFactory _httpClientFactory;
    private readonly OllamaOptions _options;
    private readonly ILogger<OllamaService> _logger;

    public OllamaService(
        IHttpClientFactory httpClientFactory,
        IOptions<OllamaOptions> options,
        ILogger<OllamaService> logger)
    {
        _httpClientFactory = httpClientFactory;
        _options = options.Value;
        _logger = logger;
    }

    public async Task<bool> IsHealthyAsync(CancellationToken cancellationToken)
    {
        try
        {
            var client = _httpClientFactory.CreateClient("Ollama");
            using var response = await client.GetAsync("/api/tags", cancellationToken);
            return response.IsSuccessStatusCode;
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            throw;
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "Ollama health check failed at {BaseUrl}", _options.BaseUrl);
            return false;
        }
    }

    public async Task<TicketAnalysis> AnalyzeTicketAsync(
        TicketDraft ticket,
        CancellationToken cancellationToken)
    {
        var prompt = BuildAnalysisPrompt(ticket);

        var requestPayload = new OllamaGenerateRequest
        {
            Model = _options.ChatModel,
            Prompt = prompt,
            Stream = false,
            Format = "json",
            Options = new OllamaGenerationOptions { Temperature = 0.1 }
        };

        var client = _httpClientFactory.CreateClient("Ollama");
        using var response = await client.PostAsJsonAsync("/api/generate", requestPayload, cancellationToken);
        response.EnsureSuccessStatusCode();

        var generateResponse = await response.Content.ReadFromJsonAsync<OllamaGenerateResponse>(
            JsonOptions,
            cancellationToken);

        var rawJson = ExtractJsonObject(generateResponse?.Response);
        if (string.IsNullOrWhiteSpace(rawJson))
        {
            _logger.LogWarning("Ollama returned an empty response during ticket analysis.");
            return CreateFallbackAnalysis(ticket);
        }

        try
        {
            var parsed = JsonSerializer.Deserialize<TicketAnalysis>(rawJson, JsonOptions);
            if (parsed is null)
            {
                _logger.LogWarning("Deserialized TicketAnalysis was null.");
                return CreateFallbackAnalysis(ticket);
            }

            parsed.DetectedErrorCodes ??= [];
            parsed.SearchKeywords ??= [];
            if (string.IsNullOrWhiteSpace(parsed.ConfidenceLevel))
            {
                parsed.ConfidenceLevel = "Low";
            }

            return parsed;
        }
        catch (JsonException ex)
        {
            _logger.LogError(ex, "Failed to deserialize TicketAnalysis JSON from Ollama.");
            return CreateFallbackAnalysis(ticket);
        }
    }

    public async Task<float[]> GenerateEmbeddingAsync(
        string text,
        CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(text))
        {
            return [];
        }

        var requestPayload = new OllamaEmbedRequest
        {
            Model = _options.EmbeddingModel,
            Input = text
        };

        var client = _httpClientFactory.CreateClient("Ollama");
        using var response = await client.PostAsJsonAsync("/api/embed", requestPayload, cancellationToken);
        response.EnsureSuccessStatusCode();

        var embedResponse = await response.Content.ReadFromJsonAsync<OllamaEmbedResponse>(
            JsonOptions,
            cancellationToken);

        if (embedResponse?.Embeddings is { Count: > 0 } && embedResponse.Embeddings[0].Length > 0)
        {
            return embedResponse.Embeddings[0];
        }

        _logger.LogWarning("Ollama /api/embed returned no embedding vectors.");
        return [];
    }

    public async Task<ResolutionRecommendation> GenerateRecommendationAsync(
        TicketDraft ticket,
        IReadOnlyList<SimilarTicket> similarTickets,
        CancellationToken cancellationToken)
    {
        if (similarTickets.Count == 0)
        {
            return new ResolutionRecommendation
            {
                Title = "No verified workaround",
                Reason = "No sufficiently similar resolved historical tickets were found to ground a verified workaround.",
                Steps = [],
                RiskLevel = "Low",
                RequiresAdminAccess = false,
                RequiresRestart = false,
                SourceReferences = []
            };
        }

        var prompt = BuildGroundedRecommendationPrompt(ticket, similarTickets);

        var requestPayload = new OllamaGenerateRequest
        {
            Model = _options.ChatModel,
            Prompt = prompt,
            Stream = false,
            Format = "json",
            Options = new OllamaGenerationOptions { Temperature = 0.1 }
        };

        var client = _httpClientFactory.CreateClient("Ollama");
        using var response = await client.PostAsJsonAsync("/api/generate", requestPayload, cancellationToken);
        response.EnsureSuccessStatusCode();

        var generateResponse = await response.Content.ReadFromJsonAsync<OllamaGenerateResponse>(
            JsonOptions,
            cancellationToken);

        var rawJson = ExtractJsonObject(generateResponse?.Response);
        if (string.IsNullOrWhiteSpace(rawJson))
        {
            _logger.LogWarning("Ollama returned an empty recommendation payload.");
            return CreateGroundedFallbackRecommendation(similarTickets);
        }

        try
        {
            var recommendation = JsonSerializer.Deserialize<ResolutionRecommendation>(rawJson, JsonOptions);
            if (recommendation is null || string.IsNullOrWhiteSpace(recommendation.Title))
            {
                return CreateGroundedFallbackRecommendation(similarTickets);
            }

            recommendation.Steps ??= [];
            recommendation.SourceReferences ??= [];

            var allowedIds = similarTickets
                .Select(s => s.Ticket.TicketId)
                .ToHashSet(StringComparer.OrdinalIgnoreCase);

            recommendation.SourceReferences = recommendation.SourceReferences
                .Where(allowedIds.Contains)
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .ToList();

            if (recommendation.SourceReferences.Count == 0)
            {
                recommendation.SourceReferences = similarTickets
                    .Select(s => s.Ticket.TicketId)
                    .Take(2)
                    .ToList();
            }

            return recommendation;
        }
        catch (JsonException ex)
        {
            _logger.LogError(ex, "Failed to deserialize ResolutionRecommendation JSON from Ollama.");
            return CreateGroundedFallbackRecommendation(similarTickets);
        }
    }

    private static string BuildAnalysisPrompt(TicketDraft ticket)
    {
        return $$"""
        Analyze the following IT support ticket draft and return ONLY valid JSON matching this exact schema:
        {
          "issueSummary": "",
          "primarySymptom": "",
          "detectedCategory": "",
          "detectedSubcategory": "",
          "detectedApplication": "",
          "detectedEnvironment": "",
          "detectedErrorCodes": [],
          "suggestedImpact": "",
          "suggestedUrgency": "",
          "suggestedPriority": "",
          "suggestedAssignmentGroup": "",
          "searchKeywords": [],
          "confidenceLevel": "Low"
        }

        Rules:
        - confidenceLevel must be one of: "High", "Medium", "Low".
        - suggestedPriority should be one of: "P1 - Critical", "P2 - High", "P3 - Medium", "P4 - Low".
        - Keep issueSummary concise (1-2 sentences).

        Ticket Details:
        Title: {{ticket.Title}}
        Description: {{ticket.Description}}
        Selected Category: {{ticket.Category}}
        Selected Subcategory: {{ticket.Subcategory}}
        Selected Application: {{ticket.ApplicationOrService}}
        Environment: {{ticket.Environment}}
        Business Impact: {{ticket.BusinessImpact}}
        Urgency: {{ticket.Urgency}}
        Troubleshooting Attempted: {{ticket.TroubleshootingAttempted}}
        """;
    }

    private static string BuildGroundedRecommendationPrompt(
        TicketDraft ticket,
        IReadOnlyList<SimilarTicket> similarTickets)
    {
        var evidenceBlocks = string.Join("\n\n", similarTickets.Select(s =>
            $"SOURCE: {s.Ticket.TicketId}\n" +
            $"ROOT CAUSE:\n{s.Ticket.RootCause}\n" +
            $"VERIFIED RESOLUTION:\n{s.Ticket.Resolution}"));

        return $$"""
        You are a support resolution assistant.
        Use only the evidence supplied below.
        Do not invent troubleshooting instructions.
        Do not invent commands.
        Do not invent configuration values.
        Do not invent URLs.
        Do not invent registry changes.
        Do not invent SQL statements.
        Do not invent security changes.
        If there is insufficient evidence, return no verified workaround.

        Return ONLY valid JSON matching this exact schema:
        {
          "title": "",
          "reason": "",
          "steps": [],
          "riskLevel": "Low",
          "requiresAdminAccess": false,
          "requiresRestart": false,
          "sourceReferences": []
        }

        User Issue:
        Title: {{ticket.Title}}
        Description: {{ticket.Description}}
        Application: {{ticket.ApplicationOrService}}
        Environment: {{ticket.Environment}}

        Verified Historical Evidence:
        {{evidenceBlocks}}
        """;
    }

    private static TicketAnalysis CreateFallbackAnalysis(TicketDraft ticket)
    {
        var summary = ticket.Description.Length > 140
            ? ticket.Description[..140].TrimEnd() + "..."
            : ticket.Description.Trim();

        return new TicketAnalysis
        {
            IssueSummary = string.IsNullOrWhiteSpace(summary) ? ticket.Title : summary,
            PrimarySymptom = ticket.Title,
            DetectedCategory = string.IsNullOrWhiteSpace(ticket.Category) ? "General IT Support" : ticket.Category,
            DetectedSubcategory = ticket.Subcategory,
            DetectedApplication = string.IsNullOrWhiteSpace(ticket.ApplicationOrService) ? "Unspecified" : ticket.ApplicationOrService,
            DetectedEnvironment = ticket.Environment,
            SuggestedImpact = ticket.BusinessImpact,
            SuggestedUrgency = ticket.Urgency,
            SuggestedPriority = "P3 - Medium",
            SuggestedAssignmentGroup = "Enterprise Service Desk",
            ConfidenceLevel = "Low"
        };
    }

    private static ResolutionRecommendation CreateGroundedFallbackRecommendation(
        IReadOnlyList<SimilarTicket> similarTickets)
    {
        var top = similarTickets[0].Ticket;
        return new ResolutionRecommendation
        {
            Title = $"Apply verified resolution from {top.TicketId}",
            Reason = $"Grounded directly from verified historical incident {top.TicketId} ({top.RootCause}).",
            Steps = [top.Resolution],
            RiskLevel = "Low",
            RequiresAdminAccess = false,
            RequiresRestart = false,
            SourceReferences = [top.TicketId]
        };
    }

    private static string? ExtractJsonObject(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
        {
            return null;
        }

        var trimmed = raw.Trim();
        var start = trimmed.IndexOf('{');
        var end = trimmed.LastIndexOf('}');
        if (start >= 0 && end > start)
        {
            return trimmed[start..(end + 1)];
        }

        return trimmed;
    }

    private sealed class OllamaGenerateRequest
    {
        [JsonPropertyName("model")]
        public string Model { get; init; } = string.Empty;

        [JsonPropertyName("prompt")]
        public string Prompt { get; init; } = string.Empty;

        [JsonPropertyName("stream")]
        public bool Stream { get; init; }

        [JsonPropertyName("format")]
        public string? Format { get; init; }

        [JsonPropertyName("options")]
        public OllamaGenerationOptions? Options { get; init; }
    }

    private sealed class OllamaGenerationOptions
    {
        [JsonPropertyName("temperature")]
        public double Temperature { get; init; }
    }

    private sealed class OllamaGenerateResponse
    {
        [JsonPropertyName("response")]
        public string? Response { get; init; }
    }

    private sealed class OllamaEmbedRequest
    {
        [JsonPropertyName("model")]
        public string Model { get; init; } = string.Empty;

        [JsonPropertyName("input")]
        public string Input { get; init; } = string.Empty;
    }

    private sealed class OllamaEmbedResponse
    {
        [JsonPropertyName("embeddings")]
        public List<float[]>? Embeddings { get; init; }
    }
}