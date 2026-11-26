$ErrorActionPreference = 'Stop'

$BaseDir = (Get-Location).Path
$ProjectRoot = Join-Path $BaseDir 'SmartSupport'
$ZipPath = Join-Path $BaseDir 'SmartSupport.zip'

$Utf8NoBom = [System.Text.UTF8Encoding]::new($false)

function Write-ProjectFile {
    param(
        [Parameter(Mandatory = $true)][string]$RelativePath,
        [Parameter(Mandatory = $true)][string]$Content
    )

    $fullPath = Join-Path $ProjectRoot $RelativePath
    $parentDir = Split-Path -Parent $fullPath
    if (-not (Test-Path $parentDir)) {
        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
    }

    [System.IO.File]::WriteAllText($fullPath, $Content.TrimStart("`r", "`n"), $Utf8NoBom)
}

Write-Host "Creating Smart AI Support Ticket Portal files in $ProjectRoot ..." -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# Root files
# ---------------------------------------------------------------------------

Write-ProjectFile 'SmartSupport.sln' @'
Microsoft Visual Studio Solution File, Format Version 12.00
# Visual Studio Version 17
VisualStudioVersion = 17.12.35527.113
MinimumVisualStudioVersion = 10.0.40219.1
Project("{FAE04EC0-301F-11D3-BF4B-00C04F79EFBC}") = "SmartSupport.Web", "src\SmartSupport.Web\SmartSupport.Web.csproj", "{B4D7B268-5F0B-4F0E-9F5B-7D8E2D4C9A11}"
EndProject
Global
	GlobalSection(SolutionConfigurationPlatforms) = preSolution
		Debug|Any CPU = Debug|Any CPU
		Release|Any CPU = Release|Any CPU
	EndGlobalSection
	GlobalSection(SolutionConfigurationPlatforms) = postSolution
		{B4D7B268-5F0B-4F0E-9F5B-7D8E2D4C9A11}.Debug|Any CPU.ActiveCfg = Debug|Any CPU
		{B4D7B268-5F0B-4F0E-9F5B-7D8E2D4C9A11}.Debug|Any CPU.Build.0 = Debug|Any CPU
		{B4D7B268-5F0B-4F0E-9F5B-7D8E2D4C9A11}.Release|Any CPU.ActiveCfg = Release|Any CPU
		{B4D7B268-5F0B-4F0E-9F5B-7D8E2D4C9A11}.Release|Any CPU.Build.0 = Release|Any CPU
	EndGlobalSection
	GlobalSection(SolutionProperties) = preSolution
		HideSolutionNode = FALSE
	EndGlobalSection
EndGlobal
'@

Write-ProjectFile 'docker-compose.yml' @'
services:
  ollama:
    image: ollama/ollama:latest
    ports:
      - "11434:11434"
    volumes:
      - ollama_data:/root/.ollama

volumes:
  ollama_data:
'@

Write-ProjectFile '.gitignore' @'
# Build outputs
bin/
obj/
out/
publish/

# User-specific & IDE files
.vs/
.vscode/*
!.vscode/settings.json
!.vscode/tasks.json
!.vscode/launch.json
!.vscode/extensions.json
*.user
*.suo
*.userosscache
*.sln.docstates

# Logs and local secrets
*.log
appsettings.Development.json
secrets.json

# OS files
.DS_Store
Thumbs.db
'@

Write-ProjectFile 'README.md' @'
# Smart AI Support Ticket Portal

An enterprise IT support ticket portal built with **.NET 10 Blazor Web App (Interactive Server)** and **local Ollama** AI inference. Ticket submission always works even when Ollama is offline.

## Prerequisites

- .NET 10 SDK
- Visual Studio Code with C# Dev Kit
- Ollama (installed locally or via Docker Compose)

## Ollama Setup

Start Ollama via Docker Compose:

    docker compose up -d

Pull the required chat and embedding models:

    ollama pull qwen2.5:1.5b
    ollama pull nomic-embed-text

If running Ollama inside Docker Compose:

    docker compose exec ollama ollama pull qwen2.5:1.5b
    docker compose exec ollama ollama pull nomic-embed-text

Verify installed models:

    ollama list

### Test Ollama Health

    curl http://localhost:11434/api/tags

## Run the Application

    dotnet restore
    dotnet build
    dotnet run --project src/SmartSupport.Web

By default, the application starts at:
- http://localhost:5088
- https://localhost:7088
'@

# ---------------------------------------------------------------------------
# Project config & entry point
# ---------------------------------------------------------------------------

Write-ProjectFile 'src/SmartSupport.Web/SmartSupport.Web.csproj' @'
<Project Sdk="Microsoft.NET.Sdk.Web">

  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
  </PropertyGroup>

</Project>
'@

Write-ProjectFile 'src/SmartSupport.Web/appsettings.json' @'
{
  "Logging": {
    "LogLevel": {
      "Default": "Information",
      "Microsoft.AspNetCore": "Warning"
    }
  },
  "AllowedHosts": "*",
  "Ollama": {
    "BaseUrl": "http://localhost:11434",
    "ChatModel": "qwen2.5:1.5b",
    "EmbeddingModel": "nomic-embed-text",
    "RequestTimeoutSeconds": 120,
    "MinimumSimilarityScore": 0.65,
    "MaxDisplayedTickets": 5
  }
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Properties/launchSettings.json' @'
{
  "$schema": "https://json.schemastore.org/launchsettings.json",
  "profiles": {
    "http": {
      "commandName": "Project",
      "dotnetRunMessages": true,
      "launchBrowser": true,
      "applicationUrl": "http://localhost:5088",
      "environmentVariables": {
        "ASPNETCORE_ENVIRONMENT": "Development"
      }
    },
    "https": {
      "commandName": "Project",
      "dotnetRunMessages": true,
      "launchBrowser": true,
      "applicationUrl": "https://localhost:7088;http://localhost:5088",
      "environmentVariables": {
        "ASPNETCORE_ENVIRONMENT": "Development"
      }
    }
  }
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Program.cs' @'
using Microsoft.Extensions.Options;
using SmartSupport.Web.Components;
using SmartSupport.Web.Models;
using SmartSupport.Web.Services;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddRazorComponents()
    .AddInteractiveServerComponents();

builder.Services.Configure<OllamaOptions>(
    builder.Configuration.GetSection(OllamaOptions.SectionName));

builder.Services.AddHttpClient("Ollama", (sp, client) =>
{
    var options = sp.GetRequiredService<IOptions<OllamaOptions>>().Value;
    var baseUrl = string.IsNullOrWhiteSpace(options.BaseUrl)
        ? "http://localhost:11434"
        : options.BaseUrl.TrimEnd('/');

    client.BaseAddress = new Uri(baseUrl);
    client.Timeout = TimeSpan.FromSeconds(Math.Max(10, options.RequestTimeoutSeconds));
});

builder.Services.AddSingleton<ITicketRepository, InMemoryTicketRepository>();
builder.Services.AddScoped<IOllamaService, OllamaService>();
builder.Services.AddSingleton<ISimilarTicketService, SimilarTicketService>();
builder.Services.AddScoped<ITicketAiOrchestrator, TicketAiOrchestrator>();

var app = builder.Build();

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Error", createScopeForErrors: true);
    app.UseHsts();
}

app.UseHttpsRedirection();
app.UseAntiforgery();

app.MapStaticAssets();
app.MapRazorComponents<App>()
    .AddInteractiveServerRenderMode();

app.Run();
'@

# ---------------------------------------------------------------------------
# Models
# ---------------------------------------------------------------------------

Write-ProjectFile 'src/SmartSupport.Web/Models/OllamaOptions.cs' @'
namespace SmartSupport.Web.Models;

public sealed class OllamaOptions
{
    public const string SectionName = "Ollama";

    public string BaseUrl { get; set; } = "http://localhost:11434";
    public string ChatModel { get; set; } = "qwen2.5:1.5b";
    public string EmbeddingModel { get; set; } = "nomic-embed-text";
    public int RequestTimeoutSeconds { get; set; } = 120;
    public double MinimumSimilarityScore { get; set; } = 0.65;
    public int MaxDisplayedTickets { get; set; } = 5;
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Models/TicketDraft.cs' @'
using System.ComponentModel.DataAnnotations;

namespace SmartSupport.Web.Models;

public sealed class TicketDraft
{
    [Required(ErrorMessage = "Please enter a ticket title.")]
    [StringLength(160, ErrorMessage = "Title cannot exceed 160 characters.")]
    public string Title { get; set; } = string.Empty;

    [Required(ErrorMessage = "Please describe the issue.")]
    [StringLength(4000, ErrorMessage = "Description cannot exceed 4000 characters.")]
    public string Description { get; set; } = string.Empty;

    public string Category { get; set; } = string.Empty;
    public string Subcategory { get; set; } = string.Empty;
    public string ApplicationOrService { get; set; } = string.Empty;
    public string Environment { get; set; } = "Production";
    public string BusinessImpact { get; set; } = "Medium - Single user or minor workflow impact";
    public string Urgency { get; set; } = "Medium";
    public string TroubleshootingAttempted { get; set; } = string.Empty;

    public TicketDraft Clone() => new()
    {
        Title = Title,
        Description = Description,
        Category = Category,
        Subcategory = Subcategory,
        ApplicationOrService = ApplicationOrService,
        Environment = Environment,
        BusinessImpact = BusinessImpact,
        Urgency = Urgency,
        TroubleshootingAttempted = TroubleshootingAttempted
    };
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Models/TicketAnalysis.cs' @'
namespace SmartSupport.Web.Models;

public sealed class TicketAnalysis
{
    public string IssueSummary { get; set; } = string.Empty;
    public string PrimarySymptom { get; set; } = string.Empty;
    public string DetectedCategory { get; set; } = string.Empty;
    public string DetectedSubcategory { get; set; } = string.Empty;
    public string DetectedApplication { get; set; } = string.Empty;
    public string DetectedEnvironment { get; set; } = string.Empty;
    public List<string> DetectedErrorCodes { get; set; } = [];
    public string SuggestedImpact { get; set; } = string.Empty;
    public string SuggestedUrgency { get; set; } = string.Empty;
    public string SuggestedPriority { get; set; } = string.Empty;
    public string SuggestedAssignmentGroup { get; set; } = string.Empty;
    public List<string> SearchKeywords { get; set; } = [];
    public string ConfidenceLevel { get; set; } = "Low";
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Models/HistoricalTicket.cs' @'
namespace SmartSupport.Web.Models;

public sealed class HistoricalTicket
{
    public string TicketId { get; set; } = string.Empty;
    public string Title { get; set; } = string.Empty;
    public string Description { get; set; } = string.Empty;
    public string Category { get; set; } = string.Empty;
    public string Application { get; set; } = string.Empty;
    public string Environment { get; set; } = string.Empty;
    public string RootCause { get; set; } = string.Empty;
    public string Resolution { get; set; } = string.Empty;
    public bool ResolutionVerified { get; set; }
    public int ReopenCount { get; set; }

    public string BuildSearchableText() =>
        $"Title: {Title}\n" +
        $"Description: {Description}\n" +
        $"Category: {Category}\n" +
        $"Application: {Application}\n" +
        $"Environment: {Environment}\n" +
        $"Root Cause: {RootCause}\n" +
        $"Resolution: {Resolution}";
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Models/SimilarTicket.cs' @'
namespace SmartSupport.Web.Models;

public sealed class SimilarTicket
{
    public HistoricalTicket Ticket { get; init; } = new();
    public double Score { get; init; }
    public string SimilarityLabel { get; init; } = "Low";
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Models/ResolutionRecommendation.cs' @'
namespace SmartSupport.Web.Models;

public sealed class ResolutionRecommendation
{
    public string Title { get; set; } = string.Empty;
    public string Reason { get; set; } = string.Empty;
    public List<string> Steps { get; set; } = [];
    public string RiskLevel { get; set; } = "Low";
    public bool RequiresAdminAccess { get; set; }
    public bool RequiresRestart { get; set; }
    public List<string> SourceReferences { get; set; } = [];
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Models/AiPaneState.cs' @'
namespace SmartSupport.Web.Models;

public enum AiAnalysisStatus
{
    Idle,
    Loading,
    Completed,
    Unavailable
}

public sealed class AiPaneState
{
    public AiAnalysisStatus Status { get; init; } = AiAnalysisStatus.Idle;
    public bool IsOllamaHealthy { get; init; }
    public TicketAnalysis? Analysis { get; init; }
    public IReadOnlyList<SimilarTicket> SimilarTickets { get; init; } = [];
    public ResolutionRecommendation? Recommendation { get; init; }
    public string? StatusMessage { get; init; }

    public static AiPaneState Idle(bool isHealthy = true) => new()
    {
        Status = AiAnalysisStatus.Idle,
        IsOllamaHealthy = isHealthy,
        StatusMessage = "Describe your issue to find similar tickets and recommended solutions."
    };

    public static AiPaneState Loading(bool isHealthy = true) => new()
    {
        Status = AiAnalysisStatus.Loading,
        IsOllamaHealthy = isHealthy
    };

    public static AiPaneState Unavailable(string? message = null) => new()
    {
        Status = AiAnalysisStatus.Unavailable,
        IsOllamaHealthy = false,
        StatusMessage = message ?? "Smart recommendations are temporarily unavailable. You can still create and submit your support ticket."
    };
}
'@

# ---------------------------------------------------------------------------
# Services
# ---------------------------------------------------------------------------

Write-ProjectFile 'src/SmartSupport.Web/Services/IOllamaService.cs' @'
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public interface IOllamaService
{
    Task<bool> IsHealthyAsync(CancellationToken cancellationToken);

    Task<TicketAnalysis> AnalyzeTicketAsync(
        TicketDraft ticket,
        CancellationToken cancellationToken);

    Task<float[]> GenerateEmbeddingAsync(
        string text,
        CancellationToken cancellationToken);

    Task<ResolutionRecommendation> GenerateRecommendationAsync(
        TicketDraft ticket,
        IReadOnlyList<SimilarTicket> similarTickets,
        CancellationToken cancellationToken);
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Services/OllamaService.cs' @'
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
'@

Write-ProjectFile 'src/SmartSupport.Web/Services/ITicketRepository.cs' @'
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public interface ITicketRepository
{
    Task<IReadOnlyList<HistoricalTicket>> GetResolvedTicketsAsync(
        CancellationToken cancellationToken = default);

    Task<string> CreateTicketAsync(
        TicketDraft draft,
        CancellationToken cancellationToken = default);
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Services/InMemoryTicketRepository.cs' @'
using System.Collections.Concurrent;
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public sealed class InMemoryTicketRepository : ITicketRepository
{
    private readonly ConcurrentBag<(string TicketId, TicketDraft Draft, DateTimeOffset CreatedAt)> _createdTickets = [];
    private int _sequence;

    private static readonly IReadOnlyList<HistoricalTicket> SampleResolvedTickets =
    [
        new()
        {
            TicketId = "INC-1001",
            Title = "Unable to log in after password reset due to cached Windows credentials",
            Description = "User reset their corporate Active Directory password via self-service portal but Outlook, Teams, and internal web apps keep prompting or failing login with invalid password.",
            Category = "Login",
            Application = "Microsoft 365 / Windows Workstation",
            Environment = "Production",
            RootCause = "Stale Windows Credential Manager and desktop token cache holding the previous password.",
            Resolution = "Open Windows Credential Manager, remove saved corporate/Office credentials, lock and unlock the workstation with the new password, and sign in again.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1002",
            Title = "Unable to log in after password reset - Active Directory account locked out",
            Description = "Immediately after resetting password, user receives 'Your account is locked' error when trying to authenticate to SSO and desktop applications.",
            Category = "Account lock",
            Application = "Enterprise SSO / Active Directory",
            Environment = "Production",
            RootCause = "A mobile device or mapped network drive repeatedly attempted authentication with the old password after reset, triggering account lockout.",
            Resolution = "Verify account lockout status in Active Directory, contact Service Desk for an account unlock, and update the saved password on any connected mobile email profile.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1003",
            Title = "Unable to log in after password reset because of expired application session",
            Description = "After password reset, user sees authentication loop or HTTP 401 session expired error when accessing the HR and Expense portal in Chrome.",
            Category = "Password reset",
            Application = "HR & Expense Portal",
            Environment = "Production",
            RootCause = "Existing browser SSO cookies and expired application session tokens conflicted with the newly issued password claim.",
            Resolution = "Sign out completely from all portal tabs, clear browser cookies and cached site data for the SSO and portal domains, restart the browser, and authenticate again.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1004",
            Title = "Unable to log in after password reset - incorrect authentication domain entered",
            Description = "User successfully changed password and tried logging in to ERP client and remote portal, receiving invalid username or password error.",
            Category = "Login",
            Application = "ERP Financial Suite",
            Environment = "Production",
            RootCause = "User entered only the short username or a legacy domain prefix instead of the required corporate UPN/authentication domain.",
            Resolution = "Authenticate using the full corporate email/UPN format with the configured corporate authentication domain rather than a legacy local or short domain prefix.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1005",
            Title = "Password reset confirmation email not arriving in external inbox",
            Description = "Contractor requested a self-service password reset link but did not receive the verification code after 15 minutes.",
            Category = "Password reset",
            Application = "Identity Self-Service Portal",
            Environment = "Production",
            RootCause = "Recovery email attribute in the identity directory pointed to an outdated personal address.",
            Resolution = "Verify user identity through Service Desk manager approval, update the recovery email attribute in the directory, and resend the reset link.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1006",
            Title = "Repeated account lockouts every morning after laptop wake",
            Description = "User account locks out within 10 minutes of logging in each morning even though they only sign in once.",
            Category = "Account lock",
            Application = "Active Directory",
            Environment = "Production",
            RootCause = "A scheduled background task or disconnected Windows mapped drive was configured with old stored credentials.",
            Resolution = "Disconnect stale mapped drives, clear old entries in Windows Credential Manager, and re-authenticate mapped resources with current credentials.",
            ResolutionVerified = true,
            ReopenCount = 1
        },
        new()
        {
            TicketId = "INC-1007",
            Title = "Corporate Wi-Fi drops intermittently in Building B third floor",
            Description = "Laptop disconnects from corporate wireless network every 20 minutes with 'No internet, secured' status.",
            Category = "Network connectivity",
            Application = "Corporate Wi-Fi",
            Environment = "Production",
            RootCause = "Local wireless access point controller channel interference and outdated laptop WLAN driver.",
            Resolution = "Update the wireless adapter driver to the approved enterprise baseline and switch to the standard corporate SSID profile.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1008",
            Title = "VPN client stuck at 'Connecting' from home network",
            Description = "Remote employee cannot establish VPN tunnel; client hangs at 40% connecting and times out after 60 seconds.",
            Category = "VPN",
            Application = "GlobalProtect VPN",
            Environment = "Production",
            RootCause = "Stale VPN gateway certificate cache and conflicting local split-tunnel DNS entry.",
            Resolution = "Refresh the VPN portal connection configuration, sign out and back into MFA prompt, and reconnect to the primary regional gateway.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1009",
            Title = "VPN connects but internal intranet hostnames do not resolve",
            Description = "VPN shows connected status, yet internal apps return DNS_PROBE_FINISHED_NXDOMAIN.",
            Category = "VPN",
            Application = "GlobalProtect VPN",
            Environment = "Production",
            RootCause = "Custom IPv6 DNS server on home router took precedence over corporate VPN DNS suffix.",
            Resolution = "Reset the network adapter DNS settings to automatic/DHCP and reconnect the VPN client so corporate DNS suffixes apply.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1010",
            Title = "Order Management Portal throws HTTP 500 on invoice export",
            Description = "Clicking Export PDF on monthly invoices produces a 500 Internal Server Error for multi-page orders.",
            Category = "Application error",
            Application = "Order Management Portal",
            Environment = "Production",
            RootCause = "PDF rendering worker ran out of temporary disk space on the application node.",
            Resolution = "Clear orphaned temporary render artifacts on the application server and recycle the PDF worker pool.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1011",
            Title = "CRM dashboard takes over 30 seconds to load customer timeline",
            Description = "Sales representatives experience severe slowdown when opening accounts with large activity histories.",
            Category = "Application performance",
            Application = "Enterprise CRM",
            Environment = "Production",
            RootCause = "Unbounded timeline query loading 5 years of historical notes without pagination.",
            Resolution = "Enable default 90-day timeline pagination filter in user workspace preferences while backend index optimization is deployed.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1012",
            Title = "Build artifact server unreachable with 503 Service Unavailable",
            Description = "Developers receive 503 errors when pulling internal NuGet packages from the artifact host.",
            Category = "Server unavailable",
            Application = "Internal Artifact Registry",
            Environment = "Staging",
            RootCause = "Reverse proxy upstream health check failed because the artifact service stopped after OS maintenance.",
            Resolution = "Start the artifact registry service on the host node and verify reverse proxy upstream health checks pass.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1013",
            Title = "Reporting database query timeout during morning ETL window",
            Description = "Finance BI reports fail with 'Execution Timeout Expired' between 07:00 and 07:45 UTC.",
            Category = "Database",
            Application = "Analytics Data Warehouse",
            Environment = "Production",
            RootCause = "Concurrent read-heavy dashboard queries contended with the unpartitioned morning ETL batch lock.",
            Resolution = "Switch BI report connection profile to the read-replica endpoint and re-run the report.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1014",
            Title = "Unable to install Visual Studio Build Tools via Company Portal",
            Description = "Software Center installation fails with 'Insufficient privileges or pending reboot required'.",
            Category = "Software installation",
            Application = "Company Software Portal",
            Environment = "Production",
            RootCause = "A pending Windows security update reboot blocked the installer package mutex.",
            Resolution = "Restart the workstation to complete pending OS updates, then retry the installation from the Company Software Portal.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1015",
            Title = "Monthly security patch fails at 35% and rolls back on laptop",
            Description = "Windows cumulative update repeatedly fails during restart and reverts changes.",
            Category = "Patching",
            Application = "Windows Update / Endpoint Management",
            Environment = "Production",
            RootCause = "Corrupted local Windows Update software distribution cache.",
            Resolution = "Run the approved endpoint patching repair action from Endpoint Support tools and re-trigger update evaluation.",
            ResolutionVerified = true,
            ReopenCount = 1
        },
        new()
        {
            TicketId = "INC-1016",
            Title = "Edge browser freezes when opening multiple SharePoint spreadsheets",
            Description = "Microsoft Edge becomes unresponsive when 4 or more SharePoint tabs are open simultaneously.",
            Category = "Browser",
            Application = "Microsoft Edge",
            Environment = "Production",
            RootCause = "Hardware graphics acceleration conflict with an outdated GPU driver and third-party extension.",
            Resolution = "Disable unapproved browser extensions, clear cached images/files, and restart Microsoft Edge.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1017",
            Title = "Outlook desktop client stuck on 'Disconnected' while webmail works",
            Description = "Outlook shows 'Need Password' or 'Disconnected' in status bar even though Outlook on the web works normally.",
            Category = "Email",
            Application = "Microsoft Outlook",
            Environment = "Production",
            RootCause = "Corrupted local Outlook OST profile token and cached modern authentication state.",
            Resolution = "Sign out of Office account in Outlook File > Office Account, clear cached Office credentials in Credential Manager, and sign back in.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1018",
            Title = "Request read/write access to Q4 Finance Audit workspace",
            Description = "New financial analyst requires contributor permissions to the Q4 Finance Audit application workspace.",
            Category = "Access request",
            Application = "Finance Audit Workspace",
            Environment = "Production",
            RootCause = "User had not yet been added to the approved RBAC security group for Q4 Finance Audit.",
            Resolution = "Obtain manager approval on the access request and add the user to the Finance-Audit-Contributors security group.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1019",
            Title = "Access denied when opening Finance shared network folder",
            Description = "Navigating to the departmental shared drive returns 'Windows cannot access \\\\fileserver\\finance-ops - You do not have permission'.",
            Category = "File-share access",
            Application = "Corporate File Server",
            Environment = "Production",
            RootCause = "User recently transferred departments and still held old group memberships without the new share ACL group.",
            Resolution = "Confirm manager approval for Finance-Ops share access, add user to the share security group, and have the user sign out and back in to refresh Kerberos group tokens.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1020",
            Title = "Cannot print to floor 4 multifunction printer after driver push",
            Description = "Print jobs remain stuck in spooler queue with 'Error - Printing' status on floor 4.",
            Category = "Application error",
            Application = "Enterprise Print Queue",
            Environment = "Production",
            RootCause = "Print spooler service hung after an interrupted printer queue update.",
            Resolution = "Remove the stalled print queue, clear pending documents, and re-add the floor 4 network printer from the print directory.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1021",
            Title = "Staging API gateway returning 502 Bad Gateway after deployment",
            Description = "QA automation tests fail against staging API gateway with 502 responses on all endpoints.",
            Category = "Server unavailable",
            Application = "API Gateway",
            Environment = "Staging",
            RootCause = "Target backend service port mismatch in the staging deployment manifest.",
            Resolution = "Roll back or correct the backend container port mapping in the staging service configuration and verify health endpoint returns 200 OK.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1022",
            Title = "SSO login prompt loops endlessly in Incognito and standard browser",
            Description = "Every login attempt redirects back to the identity provider login screen without an error message.",
            Category = "Login",
            Application = "Enterprise SSO",
            Environment = "Production",
            RootCause = "Workstation system clock drifted by more than 5 minutes, causing SAML token timestamp validation failure.",
            Resolution = "Synchronize the workstation system time with the corporate NTP time server and retry SSO login.",
            ResolutionVerified = true,
            ReopenCount = 0
        }
    ];

    public Task<IReadOnlyList<HistoricalTicket>> GetResolvedTicketsAsync(
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();
        return Task.FromResult(SampleResolvedTickets);
    }

    public Task<string> CreateTicketAsync(
        TicketDraft draft,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();

        var nextNumber = Interlocked.Increment(ref _sequence);
        var ticketId = $"INC-{DateTime.UtcNow:yyyyMMdd}-{nextNumber:D4}";
        _createdTickets.Add((ticketId, draft.Clone(), DateTimeOffset.UtcNow));

        return Task.FromResult(ticketId);
    }
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Services/ISimilarTicketService.cs' @'
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public interface ISimilarTicketService
{
    Task<IReadOnlyList<SimilarTicket>> FindSimilarTicketsAsync(
        TicketDraft draft,
        CancellationToken cancellationToken);
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Services/SimilarTicketService.cs' @'
using System.Collections.Concurrent;
using Microsoft.Extensions.Options;
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public sealed class SimilarTicketService : ISimilarTicketService
{
    private readonly ITicketRepository _ticketRepository;
    private readonly IServiceScopeFactory _scopeFactory;
    private readonly OllamaOptions _options;
    private readonly ILogger<SimilarTicketService> _logger;

    private readonly ConcurrentDictionary<string, float[]> _embeddingCache = new(StringComparer.OrdinalIgnoreCase);
    private readonly SemaphoreSlim _indexLock = new(1, 1);

    public SimilarTicketService(
        ITicketRepository ticketRepository,
        IServiceScopeFactory scopeFactory,
        IOptions<OllamaOptions> options,
        ILogger<SimilarTicketService> logger)
    {
        _ticketRepository = ticketRepository;
        _scopeFactory = scopeFactory;
        _options = options.Value;
        _logger = logger;
    }

    public async Task<IReadOnlyList<SimilarTicket>> FindSimilarTicketsAsync(
        TicketDraft draft,
        CancellationToken cancellationToken)
    {
        var queryText = BuildQueryText(draft);
        if (string.IsNullOrWhiteSpace(queryText))
        {
            return [];
        }

        using var scope = _scopeFactory.CreateScope();
        var ollamaService = scope.ServiceProvider.GetRequiredService<IOllamaService>();

        var queryEmbedding = await ollamaService.GenerateEmbeddingAsync(queryText, cancellationToken);
        if (queryEmbedding.Length == 0)
        {
            _logger.LogWarning("Query embedding was empty; cannot compute semantic similarity.");
            return [];
        }

        var historicalTickets = await _ticketRepository.GetResolvedTicketsAsync(cancellationToken);
        await EnsureHistoricalEmbeddingsAsync(historicalTickets, ollamaService, cancellationToken);

        var minThreshold = _options.MinimumSimilarityScore;
        var maxResults = Math.Max(1, _options.MaxDisplayedTickets);

        var matches = new List<SimilarTicket>();

        foreach (var ticket in historicalTickets)
        {
            cancellationToken.ThrowIfCancellationRequested();

            if (!ticket.ResolutionVerified)
            {
                continue;
            }

            if (!_embeddingCache.TryGetValue(ticket.TicketId, out var ticketEmbedding) || ticketEmbedding.Length == 0)
            {
                continue;
            }

            var similarity = ComputeCosineSimilarity(queryEmbedding, ticketEmbedding);
            if (similarity is null || similarity.Value < minThreshold)
            {
                continue;
            }

            matches.Add(new SimilarTicket
            {
                Ticket = ticket,
                Score = similarity.Value,
                SimilarityLabel = MapSimilarityLabel(similarity.Value)
            });
        }

        return matches
            .OrderByDescending(m => m.Score)
            .ThenBy(m => m.Ticket.ReopenCount)
            .Take(maxResults)
            .ToList();
    }

    private async Task EnsureHistoricalEmbeddingsAsync(
        IReadOnlyList<HistoricalTicket> tickets,
        IOllamaService ollamaService,
        CancellationToken cancellationToken)
    {
        var missingTickets = tickets
            .Where(t => !_embeddingCache.ContainsKey(t.TicketId))
            .ToList();

        if (missingTickets.Count == 0)
        {
            return;
        }

        await _indexLock.WaitAsync(cancellationToken);
        try
        {
            foreach (var ticket in tickets)
            {
                cancellationToken.ThrowIfCancellationRequested();

                if (_embeddingCache.ContainsKey(ticket.TicketId))
                {
                    continue;
                }

                var embedding = await ollamaService.GenerateEmbeddingAsync(
                    ticket.BuildSearchableText(),
                    cancellationToken);

                if (embedding.Length > 0)
                {
                    _embeddingCache[ticket.TicketId] = embedding;
                }
            }
        }
        finally
        {
            _indexLock.Release();
        }
    }

    private static double? ComputeCosineSimilarity(float[] a, float[] b)
    {
        if (a.Length == 0 || b.Length == 0 || a.Length != b.Length)
        {
            return null;
        }

        double dotAB = 0;
        double dotAA = 0;
        double dotBB = 0;

        for (var i = 0; i < a.Length; i++)
        {
            double va = a[i];
            double vb = b[i];
            dotAB += va * vb;
            dotAA += va * va;
            dotBB += vb * vb;
        }

        var denominator = Math.Sqrt(dotAA) * Math.Sqrt(dotBB);
        if (denominator <= double.Epsilon)
        {
            return null;
        }

        return dotAB / denominator;
    }

    private static string MapSimilarityLabel(double score)
    {
        if (score >= 0.82)
        {
            return "High";
        }

        if (score >= 0.70)
        {
            return "Medium";
        }

        return "Low";
    }

    private static string BuildQueryText(TicketDraft draft)
    {
        var parts = new List<string>();
        if (!string.IsNullOrWhiteSpace(draft.Title))
        {
            parts.Add($"Title: {draft.Title.Trim()}");
        }

        parts.Add($"Description: {draft.Description.Trim()}");

        if (!string.IsNullOrWhiteSpace(draft.Category))
        {
            parts.Add($"Category: {draft.Category.Trim()}");
        }

        if (!string.IsNullOrWhiteSpace(draft.ApplicationOrService))
        {
            parts.Add($"Application: {draft.ApplicationOrService.Trim()}");
        }

        if (!string.IsNullOrWhiteSpace(draft.Environment))
        {
            parts.Add($"Environment: {draft.Environment.Trim()}");
        }

        return string.Join("\n", parts);
    }
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Services/ITicketAiOrchestrator.cs' @'
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public interface ITicketAiOrchestrator
{
    Task<bool> CheckHealthAsync(CancellationToken cancellationToken);

    Task<AiPaneState> AnalyzeAndRecommendAsync(
        TicketDraft draft,
        CancellationToken cancellationToken);
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Services/TicketAiOrchestrator.cs' @'
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public sealed class TicketAiOrchestrator : ITicketAiOrchestrator
{
    private readonly IOllamaService _ollamaService;
    private readonly ISimilarTicketService _similarTicketService;
    private readonly ILogger<TicketAiOrchestrator> _logger;

    public TicketAiOrchestrator(
        IOllamaService ollamaService,
        ISimilarTicketService similarTicketService,
        ILogger<TicketAiOrchestrator> logger)
    {
        _ollamaService = ollamaService;
        _similarTicketService = similarTicketService;
        _logger = logger;
    }

    public Task<bool> CheckHealthAsync(CancellationToken cancellationToken) =>
        _ollamaService.IsHealthyAsync(cancellationToken);

    public async Task<AiPaneState> AnalyzeAndRecommendAsync(
        TicketDraft draft,
        CancellationToken cancellationToken)
    {
        try
        {
            var isHealthy = await _ollamaService.IsHealthyAsync(cancellationToken);
            if (!isHealthy)
            {
                return AiPaneState.Unavailable();
            }

            var analysisTask = _ollamaService.AnalyzeTicketAsync(draft, cancellationToken);
            var similarTicketsTask = _similarTicketService.FindSimilarTicketsAsync(draft, cancellationToken);

            await Task.WhenAll(analysisTask, similarTicketsTask);

            var analysis = await analysisTask;
            var similarTickets = await similarTicketsTask;

            var recommendation = await _ollamaService.GenerateRecommendationAsync(
                draft,
                similarTickets,
                cancellationToken);

            return new AiPaneState
            {
                Status = AiAnalysisStatus.Completed,
                IsOllamaHealthy = true,
                Analysis = analysis,
                SimilarTickets = similarTickets,
                Recommendation = recommendation
            };
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            throw;
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "AI orchestration failed; returning graceful unavailable state.");
            return AiPaneState.Unavailable();
        }
    }
}
'@

# ---------------------------------------------------------------------------
# Razor components & layout
# ---------------------------------------------------------------------------

Write-ProjectFile 'src/SmartSupport.Web/Components/_Imports.razor' @'
@using System.Net.Http
@using System.Net.Http.Json
@using Microsoft.AspNetCore.Components.Forms
@using Microsoft.AspNetCore.Components.Routing
@using Microsoft.AspNetCore.Components.Web
@using static Microsoft.AspNetCore.Components.Web.RenderMode
@using Microsoft.AspNetCore.Components.Web.Virtualization
@using Microsoft.JSInterop
@using SmartSupport.Web
@using SmartSupport.Web.Components
@using SmartSupport.Web.Components.Layout
@using SmartSupport.Web.Models
@using SmartSupport.Web.Services
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/App.razor' @'
<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <base href="/" />
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
          rel="stylesheet"
          integrity="sha384-QWTKZyjpPEjISv5WaRU9OFeRpok6YctnYmDr5pNlyT2bRjXh0JMhjY6hW+ALEwIH"
          crossorigin="anonymous" />
    <link rel="stylesheet" href="@Assets["app.css"]" />
    <ImportMap />
    <HeadOutlet @rendermode="InteractiveServer" />
</head>

<body>
    <Routes @rendermode="InteractiveServer" />
    <script src="@Assets["_framework/blazor.web.js"]"></script>
</body>

</html>
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/Routes.razor' @'
<Router AppAssembly="typeof(Program).Assembly">
    <Found Context="routeData">
        <RouteView RouteData="routeData" DefaultLayout="typeof(Layout.MainLayout)" />
        <FocusOnNavigate RouteData="routeData" Selector="h1" />
    </Found>
</Router>
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/Layout/MainLayout.razor' @'
@inherits LayoutComponentBase

<div class="portal-shell">
    <header class="portal-navbar shadow-sm">
        <div class="container-fluid px-4 py-3 d-flex flex-wrap align-items-center justify-content-between gap-2">
            <div class="d-flex align-items-center gap-3">
                <div class="brand-badge">AI</div>
                <div>
                    <h1 class="h5 mb-0 fw-semibold text-dark">Smart AI Support Ticket Portal</h1>
                    <p class="small text-muted mb-0">Enterprise IT Service Desk &amp; Grounded Self-Resolution</p>
                </div>
            </div>
            <OllamaStatusIndicator />
        </div>
    </header>

    <main class="container-fluid px-4 py-4">
        @Body
    </main>
</div>
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/OllamaStatusIndicator.razor' @'
@inject ITicketAiOrchestrator Orchestrator

<div class="d-inline-flex align-items-center gap-2 px-3 py-1 rounded-pill status-pill @( _isChecking ? "status-checking" : _isHealthy ? "status-online" : "status-offline")">
    <span class="status-dot"></span>
    <span class="small fw-medium">
        @if (_isChecking)
        {
            <text>Checking Local AI...</text>
        }
        else if (_isHealthy)
        {
            <text>Ollama AI Connected</text>
        }
        else
        {
            <text>Ollama AI Offline (Ticket Submission Ready)</text>
        }
    </span>
    <button type="button"
            class="btn btn-link btn-sm p-0 ms-1 text-decoration-none"
            title="Refresh Ollama connection status"
            @onclick="CheckHealthAsync"
            disabled="@_isChecking">
        &#x21bb;
    </button>
</div>

@code {
    private bool _isChecking = true;
    private bool _isHealthy;

    protected override async Task OnInitializedAsync()
    {
        await CheckHealthAsync();
    }

    private async Task CheckHealthAsync()
    {
        _isChecking = true;
        try
        {
            using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(5));
            _isHealthy = await Orchestrator.CheckHealthAsync(cts.Token);
        }
        catch
        {
            _isHealthy = false;
        }
        finally
        {
            _isChecking = false;
        }
    }
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/TicketCreationForm.razor' @'
<div class="card enterprise-card border-0">
    <div class="card-header bg-white border-bottom px-4 py-3 d-flex justify-content-between align-items-center">
        <div>
            <h2 class="h5 mb-0 fw-semibold text-dark">Create Support Ticket</h2>
            <small class="text-muted">Provide issue details below. Ticket submission is always available.</small>
        </div>
        <span class="badge badge-primary-soft">Service Desk</span>
    </div>

    <div class="card-body p-4">
        @if (!string.IsNullOrWhiteSpace(CreatedTicketId))
        {
            <div class="alert alert-success d-flex align-items-center justify-content-between mb-4" role="alert">
                <div>
                    <strong>Ticket Created Successfully:</strong>
                    <span class="ms-1 fw-semibold">@CreatedTicketId</span>
                    <div class="small mt-1">Your incident has been logged and queued for support review.</div>
                </div>
                <button type="button" class="btn-close" aria-label="Dismiss" @onclick="OnDismissSuccess"></button>
            </div>
        }

        <EditForm EditContext="_editContext" OnValidSubmit="HandleValidSubmitAsync">
            <DataAnnotationsValidator />

            <div class="mb-3">
                <label for="ticketTitle" class="form-label fw-medium">
                    Ticket title <span class="text-danger">*</span>
                </label>
                <InputText id="ticketTitle"
                           class="form-control"
                           placeholder="e.g., Unable to log in after password reset"
                           @bind-Value="Draft.Title" />
                <ValidationMessage For="@(() => Draft.Title)" class="text-danger small mt-1" />
            </div>

            <div class="mb-3">
                <div class="d-flex justify-content-between align-items-center mb-1">
                    <label for="issueDescription" class="form-label fw-medium mb-0">
                        Issue description <span class="text-danger">*</span>
                    </label>
                    <small class="text-muted">@Draft.Description.Length / 4000 characters</small>
                </div>
                <textarea id="issueDescription"
                          class="form-control"
                          rows="5"
                          maxlength="4000"
                          placeholder="Describe the issue, affected application or service, error message, when the problem started, business impact, and troubleshooting already attempted."
                          value="@Draft.Description"
                          @oninput="HandleDescriptionInputAsync"></textarea>
                <div class="d-flex justify-content-between align-items-center mt-1">
                    <ValidationMessage For="@(() => Draft.Description)" class="text-danger small" />
                    <small class="text-muted">
                        AI analysis starts automatically at 30+ characters and 5+ meaningful words.
                    </small>
                </div>
            </div>

            <div class="row g-3 mb-3">
                <div class="col-md-6">
                    <label for="category" class="form-label fw-medium">Category</label>
                    <InputSelect id="category" class="form-select" @bind-Value="Draft.Category">
                        <option value="">-- Select category --</option>
                        @foreach (var category in Categories)
                        {
                            <option value="@category">@category</option>
                        }
                    </InputSelect>
                </div>
                <div class="col-md-6">
                    <label for="subcategory" class="form-label fw-medium">Subcategory</label>
                    <InputText id="subcategory"
                               class="form-control"
                               placeholder="e.g., SSO Authentication, Account Unlock"
                               @bind-Value="Draft.Subcategory" />
                </div>
            </div>

            <div class="row g-3 mb-3">
                <div class="col-md-6">
                    <label for="application" class="form-label fw-medium">Application / Service</label>
                    <InputText id="application"
                               class="form-control"
                               placeholder="e.g., Enterprise SSO, Microsoft 365, VPN"
                               @bind-Value="Draft.ApplicationOrService" />
                </div>
                <div class="col-md-6">
                    <label for="environment" class="form-label fw-medium">Environment</label>
                    <InputSelect id="environment" class="form-select" @bind-Value="Draft.Environment">
                        <option value="Production">Production</option>
                        <option value="Staging">Staging</option>
                        <option value="UAT">UAT</option>
                        <option value="Development">Development</option>
                    </InputSelect>
                </div>
            </div>

            <div class="row g-3 mb-3">
                <div class="col-md-6">
                    <label for="impact" class="form-label fw-medium">Business impact</label>
                    <InputSelect id="impact" class="form-select" @bind-Value="Draft.BusinessImpact">
                        <option value="Critical - Organization-wide outage">Critical - Organization-wide outage</option>
                        <option value="High - Department or key workflow blocked">High - Department or key workflow blocked</option>
                        <option value="Medium - Single user or minor workflow impact">Medium - Single user or minor workflow impact</option>
                        <option value="Low - Minimal impact or general inquiry">Low - Minimal impact or general inquiry</option>
                    </InputSelect>
                </div>
                <div class="col-md-6">
                    <label for="urgency" class="form-label fw-medium">Urgency</label>
                    <InputSelect id="urgency" class="form-select" @bind-Value="Draft.Urgency">
                        <option value="Critical">Critical</option>
                        <option value="High">High</option>
                        <option value="Medium">Medium</option>
                        <option value="Low">Low</option>
                    </InputSelect>
                </div>
            </div>

            <div class="mb-4">
                <label for="troubleshooting" class="form-label fw-medium">Troubleshooting already attempted</label>
                <InputTextArea id="troubleshooting"
                               class="form-control"
                               rows="3"
                               placeholder="List steps already tried, restarts, error codes observed, or AI-suggested steps attempted..."
                               @bind-Value="Draft.TroubleshootingAttempted" />
            </div>

            <div class="d-flex flex-wrap gap-2 justify-content-end pt-2 border-top">
                <button type="button"
                        class="btn btn-outline-secondary px-4"
                        @onclick="OnClear"
                        disabled="@IsSubmitting">
                    Clear
                </button>
                <button type="submit"
                        class="btn btn-primary-enterprise px-4"
                        disabled="@IsSubmitting">
                    @if (IsSubmitting)
                    {
                        <span class="spinner-border spinner-border-sm me-2" role="status" aria-hidden="true"></span>
                        <span>Creating Ticket...</span>
                    }
                    else
                    {
                        <span>Create Ticket</span>
                    }
                </button>
            </div>
        </EditForm>
    </div>
</div>

@code {
    private static readonly string[] Categories =
    [
        "Login",
        "Password reset",
        "Account lock",
        "Network connectivity",
        "VPN",
        "Application error",
        "Application performance",
        "Server unavailable",
        "Database",
        "Software installation",
        "Patching",
        "Browser",
        "Email",
        "Access request",
        "File-share access"
    ];

    private EditContext _editContext = default!;
    private TicketDraft? _trackedDraft;

    [Parameter, EditorRequired]
    public TicketDraft Draft { get; set; } = new();

    [Parameter]
    public EventCallback<string> OnDescriptionChanged { get; set; }

    [Parameter]
    public EventCallback OnSubmitTicket { get; set; }

    [Parameter]
    public EventCallback OnClear { get; set; }

    [Parameter]
    public EventCallback OnDismissSuccess { get; set; }

    [Parameter]
    public bool IsSubmitting { get; set; }

    [Parameter]
    public string? CreatedTicketId { get; set; }

    protected override void OnParametersSet()
    {
        if (!ReferenceEquals(_trackedDraft, Draft))
        {
            _trackedDraft = Draft;
            _editContext = new EditContext(Draft);
        }
    }

    private async Task HandleDescriptionInputAsync(ChangeEventArgs e)
    {
        var updated = e.Value?.ToString() ?? string.Empty;
        Draft.Description = updated;
        _editContext.NotifyFieldChanged(FieldIdentifier.Create(() => Draft.Description));
        await OnDescriptionChanged.InvokeAsync(updated);
    }

    private async Task HandleValidSubmitAsync()
    {
        await OnSubmitTicket.InvokeAsync();
    }
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/AiUnderstandingCard.razor' @'
<div class="card border-0 bg-light-subtle rounded-3 mb-3">
    <div class="card-body p-3">
        <div class="d-flex justify-content-between align-items-center mb-2">
            <h3 class="h6 mb-0 fw-semibold text-purple-accent">AI Understanding</h3>
            <span class="badge @GetConfidenceBadgeClass(Analysis.ConfidenceLevel)">
                Confidence: @Analysis.ConfidenceLevel
            </span>
        </div>

        <p class="small text-dark mb-3">@Analysis.IssueSummary</p>

        <div class="row g-2 small">
            <div class="col-6">
                <div class="text-muted">Detected category</div>
                <div class="fw-medium">@DisplayOrFallback(Analysis.DetectedCategory)</div>
            </div>
            <div class="col-6">
                <div class="text-muted">Detected application</div>
                <div class="fw-medium">@DisplayOrFallback(Analysis.DetectedApplication)</div>
            </div>
            <div class="col-6">
                <div class="text-muted">Suggested priority</div>
                <div class="fw-medium">@DisplayOrFallback(Analysis.SuggestedPriority)</div>
            </div>
            <div class="col-6">
                <div class="text-muted">Assignment group</div>
                <div class="fw-medium">@DisplayOrFallback(Analysis.SuggestedAssignmentGroup)</div>
            </div>
        </div>
    </div>
</div>

@code {
    [Parameter, EditorRequired]
    public TicketAnalysis Analysis { get; set; } = new();

    private static string DisplayOrFallback(string? value) =>
        string.IsNullOrWhiteSpace(value) ? "Not specified" : value;

    private static string GetConfidenceBadgeClass(string? level) =>
        level?.Trim().ToLowerInvariant() switch
        {
            "high" => "bg-success-subtle text-success-emphasis",
            "medium" => "bg-warning-subtle text-warning-emphasis",
            _ => "bg-secondary-subtle text-secondary-emphasis"
        };
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/SimilarTicketCard.razor' @'
<div class="card border rounded-3 mb-2 similar-ticket-card">
    <div class="card-body p-3">
        <div class="d-flex justify-content-between align-items-start gap-2 mb-1">
            <span class="badge badge-teal-soft fw-semibold">@SimilarTicket.Ticket.TicketId</span>
            <span class="badge @GetSimilarityBadgeClass(SimilarTicket.SimilarityLabel)">
                Similarity: @SimilarTicket.SimilarityLabel
            </span>
        </div>

        <h4 class="h6 fw-semibold mb-2 text-dark">@SimilarTicket.Ticket.Title</h4>

        <div class="small mb-2">
            <span class="fw-semibold text-muted">Root cause:</span>
            <span class="text-dark"> @SimilarTicket.Ticket.RootCause</span>
        </div>

        <div class="small">
            <span class="fw-semibold text-muted">Resolution:</span>
            <span class="text-dark"> @SimilarTicket.Ticket.Resolution</span>
        </div>
    </div>
</div>

@code {
    [Parameter, EditorRequired]
    public SimilarTicket SimilarTicket { get; set; } = new();

    private static string GetSimilarityBadgeClass(string label) =>
        label.ToLowerInvariant() switch
        {
            "high" => "bg-success-subtle text-success-emphasis",
            "medium" => "bg-info-subtle text-info-emphasis",
            _ => "bg-secondary-subtle text-secondary-emphasis"
        };
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/RecommendedSolutionCard.razor' @'
<div class="card border-0 recommendation-card rounded-3">
    <div class="card-body p-3">
        <div class="d-flex justify-content-between align-items-center mb-2">
            <h3 class="h6 mb-0 fw-semibold text-teal-accent">Recommended Solution</h3>
            <span class="badge bg-light text-dark border">Risk: @Recommendation.RiskLevel</span>
        </div>

        <h4 class="h6 fw-semibold text-dark mb-1">@Recommendation.Title</h4>

        @if (!string.IsNullOrWhiteSpace(Recommendation.Reason))
        {
            <p class="small text-muted mb-2">@Recommendation.Reason</p>
        }

        @if (Recommendation.Steps.Count > 0)
        {
            <ol class="small ps-3 mb-3">
                @foreach (var step in Recommendation.Steps)
                {
                    <li class="mb-1">@step</li>
                }
            </ol>
        }

        @if (Recommendation.SourceReferences.Count > 0)
        {
            <div class="small mb-3">
                <span class="text-muted fw-medium">Source references:</span>
                @foreach (var source in Recommendation.SourceReferences)
                {
                    <span class="badge bg-light text-dark border ms-1">@source</span>
                }
            </div>
        }

        <div class="d-grid gap-2">
            <button type="button"
                    class="btn btn-teal-enterprise btn-sm fw-medium"
                    @onclick="OnSolvedIssue">
                This solved my issue
            </button>
            <button type="button"
                    class="btn btn-outline-warning btn-sm fw-medium text-dark"
                    @onclick="OnIssueStillExists">
                Issue still exists
            </button>
            <button type="button"
                    class="btn btn-outline-primary btn-sm fw-medium"
                    @onclick="OnCreateTicketAnyway">
                Create ticket anyway
            </button>
        </div>
    </div>
</div>

@code {
    [Parameter, EditorRequired]
    public ResolutionRecommendation Recommendation { get; set; } = new();

    [Parameter]
    public EventCallback OnSolvedIssue { get; set; }

    [Parameter]
    public EventCallback OnIssueStillExists { get; set; }

    [Parameter]
    public EventCallback OnCreateTicketAnyway { get; set; }
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/SmartResolutionPane.razor' @'
<div class="card enterprise-card border-0 ai-sticky-pane">
    <div class="card-header bg-white border-bottom px-4 py-3 d-flex justify-content-between align-items-center">
        <div>
            <h2 class="h5 mb-0 fw-semibold text-dark">Smart Resolution Assistant</h2>
            <small class="text-muted">Grounded in verified historical incidents</small>
        </div>
        <span class="badge badge-purple-soft">Local AI</span>
    </div>

    <div class="card-body p-4">
        @if (!string.IsNullOrWhiteSpace(DecisionFeedbackMessage))
        {
            <div class="alert @(IsResolvedWithoutTicket ? "alert-success" : "alert-info") small mb-3" role="alert">
                @DecisionFeedbackMessage
            </div>
        }

        @switch (State.Status)
        {
            case AiAnalysisStatus.Idle:
                <div class="text-center py-4 px-2">
                    <div class="ai-empty-icon mx-auto mb-3">&#x2728;</div>
                    <p class="text-muted mb-0">
                        Describe your issue to find similar tickets and recommended solutions.
                    </p>
                </div>
                break;

            case AiAnalysisStatus.Loading:
                <div class="text-center py-5">
                    <div class="spinner-border text-primary mb-3" role="status">
                        <span class="visually-hidden">Analyzing issue...</span>
                    </div>
                    <p class="fw-medium text-dark mb-1">Analyzing ticket &amp; searching historical solutions...</p>
                    <p class="small text-muted mb-0">Matching semantic embeddings against verified resolutions</p>
                </div>
                break;

            case AiAnalysisStatus.Unavailable:
                <div class="alert alert-warning border-0 small mb-0" role="alert">
                    @State.StatusMessage
                </div>
                break;

            case AiAnalysisStatus.Completed:
                @if (State.Analysis is not null)
                {
                    <AiUnderstandingCard Analysis="State.Analysis" />
                }

                <div class="mb-3">
                    <div class="d-flex justify-content-between align-items-center mb-2">
                        <h3 class="h6 mb-0 fw-semibold text-dark">Similar Resolved Tickets</h3>
                        <span class="small text-muted">@State.SimilarTickets.Count found</span>
                    </div>

                    @if (State.SimilarTickets.Count == 0)
                    {
                        <div class="p-3 rounded-3 bg-light small text-muted">
                            No historical resolved tickets met the similarity threshold.
                        </div>
                    }
                    else
                    {
                        @foreach (var match in State.SimilarTickets)
                        {
                            <SimilarTicketCard SimilarTicket="match" />
                        }
                    }
                </div>

                @if (State.Recommendation is not null)
                {
                    <RecommendedSolutionCard Recommendation="State.Recommendation"
                                             OnSolvedIssue="OnSolvedIssue"
                                             OnIssueStillExists="OnIssueStillExists"
                                             OnCreateTicketAnyway="OnCreateTicketAnyway" />
                }
                break;
        }
    </div>
</div>

@code {
    [Parameter, EditorRequired]
    public AiPaneState State { get; set; } = AiPaneState.Idle();

    [Parameter]
    public string? DecisionFeedbackMessage { get; set; }

    [Parameter]
    public bool IsResolvedWithoutTicket { get; set; }

    [Parameter]
    public EventCallback OnSolvedIssue { get; set; }

    [Parameter]
    public EventCallback OnIssueStillExists { get; set; }

    [Parameter]
    public EventCallback OnCreateTicketAnyway { get; set; }
}
'@

Write-ProjectFile 'src/SmartSupport.Web/Components/Pages/Home.razor' @'
@page "/"
@implements IDisposable
@inject ITicketAiOrchestrator Orchestrator
@inject ITicketRepository TicketRepository

<PageTitle>Smart AI Support Ticket Portal</PageTitle>

<div class="row g-4 align-items-start">
    <section class="col-lg-8">
        <TicketCreationForm Draft="_draft"
                            IsSubmitting="_isSubmitting"
                            CreatedTicketId="_createdTicketId"
                            OnDescriptionChanged="HandleDescriptionChangedAsync"
                            OnSubmitTicket="HandleCreateTicketAsync"
                            OnClear="HandleClear"
                            OnDismissSuccess="() => _createdTicketId = null" />
    </section>

    <aside class="col-lg-4">
        <SmartResolutionPane State="_aiState"
                             DecisionFeedbackMessage="_decisionMessage"
                             IsResolvedWithoutTicket="_resolvedWithoutTicket"
                             OnSolvedIssue="HandleSolvedIssue"
                             OnIssueStillExists="HandleIssueStillExists"
                             OnCreateTicketAnyway="HandleCreateTicketAsync" />
    </aside>
</div>

@code {
    private static readonly char[] WordSeparators =
        [' ', '\t', '\r', '\n', '.', ',', ';', ':', '!', '?', '(', ')', '[', ']', '"', '\''];

    private TicketDraft _draft = new();
    private AiPaneState _aiState = AiPaneState.Idle();

    private CancellationTokenSource? _debounceCts;
    private long _latestRequestVersion;

    private bool _isSubmitting;
    private string? _createdTicketId;
    private string? _decisionMessage;
    private bool _resolvedWithoutTicket;

    private async Task HandleDescriptionChangedAsync(string description)
    {
        CancelPendingAnalysis();
        _decisionMessage = null;
        _resolvedWithoutTicket = false;

        if (!MeetsAiTriggerThreshold(description))
        {
            Interlocked.Increment(ref _latestRequestVersion);
            _aiState = AiPaneState.Idle();
            return;
        }

        var cts = new CancellationTokenSource();
        _debounceCts = cts;
        var requestVersion = Interlocked.Increment(ref _latestRequestVersion);

        try
        {
            await Task.Delay(800, cts.Token);

            if (cts.IsCancellationRequested || requestVersion != Interlocked.Read(ref _latestRequestVersion))
            {
                return;
            }

            _aiState = AiPaneState.Loading();
            StateHasChanged();

            var snapshot = _draft.Clone();
            var result = await Orchestrator.AnalyzeAndRecommendAsync(snapshot, cts.Token);

            if (cts.IsCancellationRequested || requestVersion != Interlocked.Read(ref _latestRequestVersion))
            {
                return;
            }

            _aiState = result;
        }
        catch (OperationCanceledException)
        {
        }
    }

    private async Task HandleCreateTicketAsync()
    {
        if (string.IsNullOrWhiteSpace(_draft.Title) || string.IsNullOrWhiteSpace(_draft.Description))
        {
            _decisionMessage = "Please fill in both Ticket title and Issue description to submit.";
            _resolvedWithoutTicket = false;
            return;
        }

        _isSubmitting = true;
        try
        {
            _createdTicketId = await TicketRepository.CreateTicketAsync(_draft);
            _decisionMessage = null;
            _resolvedWithoutTicket = false;
        }
        finally
        {
            _isSubmitting = false;
        }
    }

    private void HandleSolvedIssue()
    {
        _resolvedWithoutTicket = true;
        _decisionMessage = "Your issue appears to be resolved. No support ticket was created.";
    }

    private void HandleIssueStillExists()
    {
        _resolvedWithoutTicket = false;
        _decisionMessage = "The suggested solution did not resolve the issue. You can continue creating the ticket, and the troubleshooting details will be included automatically.";

        var notes = new List<string>();
        if (!string.IsNullOrWhiteSpace(_aiState.Analysis?.IssueSummary))
        {
            notes.Add($"[AI Summary] {_aiState.Analysis.IssueSummary}");
        }

        if (_aiState.SimilarTickets.Count > 0)
        {
            var refs = string.Join(", ", _aiState.SimilarTickets.Select(t => t.Ticket.TicketId));
            notes.Add($"[Similar Ticket References] {refs}");
        }

        if (_aiState.Recommendation is not null && !string.IsNullOrWhiteSpace(_aiState.Recommendation.Title))
        {
            var steps = _aiState.Recommendation.Steps.Count > 0
                ? string.Join(" | ", _aiState.Recommendation.Steps)
                : _aiState.Recommendation.Title;
            notes.Add($"[Attempted AI Resolution] {_aiState.Recommendation.Title}: {steps}");
        }

        var appendedBlock = string.Join(Environment.NewLine, notes);
        if (!string.IsNullOrWhiteSpace(appendedBlock) &&
            !_draft.TroubleshootingAttempted.Contains("[Attempted AI Resolution]", StringComparison.Ordinal))
        {
            _draft.TroubleshootingAttempted = string.IsNullOrWhiteSpace(_draft.TroubleshootingAttempted)
                ? appendedBlock
                : $"{_draft.TroubleshootingAttempted.TrimEnd()}{Environment.NewLine}{Environment.NewLine}{appendedBlock}";
        }
    }

    private void HandleClear()
    {
        CancelPendingAnalysis();
        Interlocked.Increment(ref _latestRequestVersion);

        _draft = new TicketDraft();
        _aiState = AiPaneState.Idle();
        _createdTicketId = null;
        _decisionMessage = null;
        _resolvedWithoutTicket = false;
    }

    private static bool MeetsAiTriggerThreshold(string? description)
    {
        if (string.IsNullOrWhiteSpace(description) || description.Trim().Length < 30)
        {
            return false;
        }

        var meaningfulWordCount = description
            .Split(WordSeparators, StringSplitOptions.RemoveEmptyEntries)
            .Count(word => word.Length >= 2 && word.Any(char.IsLetterOrDigit));

        return meaningfulWordCount >= 5;
    }

    private void CancelPendingAnalysis()
    {
        if (_debounceCts is null)
        {
            return;
        }

        try
        {
            _debounceCts.Cancel();
        }
        catch (ObjectDisposedException)
        {
        }
        finally
        {
            _debounceCts.Dispose();
            _debounceCts = null;
        }
    }

    public void Dispose()
    {
        CancelPendingAnalysis();
    }
}
'@

# ---------------------------------------------------------------------------
# CSS
# ---------------------------------------------------------------------------

Write-ProjectFile 'src/SmartSupport.Web/wwwroot/app.css' @'
:root {
    --portal-primary: #3546E8;
    --portal-teal: #0EA5A4;
    --portal-purple: #6D3BD1;
    --portal-bg: #F5F7FB;
    --portal-card: #FFFFFF;
}

html, body {
    background-color: var(--portal-bg);
    color: #1E293B;
    font-family: 'Segoe UI', system-ui, -apple-system, BlinkMacSystemFont, sans-serif;
    min-height: 100vh;
}

.portal-shell {
    min-height: 100vh;
    background-color: var(--portal-bg);
}

.portal-navbar {
    background-color: var(--portal-card);
    border-bottom: 1px solid #E2E8F0;
}

.brand-badge {
    width: 40px;
    height: 40px;
    border-radius: 10px;
    background: linear-gradient(135deg, var(--portal-primary), var(--portal-purple));
    color: #FFFFFF;
    font-weight: 700;
    display: flex;
    align-items: center;
    justify-content: center;
    letter-spacing: 0.5px;
}

.enterprise-card {
    background-color: var(--portal-card);
    border-radius: 14px;
    box-shadow: 0 4px 20px rgba(15, 23, 42, 0.06);
    overflow: hidden;
}

.btn-primary-enterprise {
    background-color: var(--portal-primary);
    border-color: var(--portal-primary);
    color: #FFFFFF;
    font-weight: 500;
}

.btn-primary-enterprise:hover,
.btn-primary-enterprise:focus {
    background-color: #2938C7;
    border-color: #2938C7;
    color: #FFFFFF;
}

.btn-teal-enterprise {
    background-color: var(--portal-teal);
    border-color: var(--portal-teal);
    color: #FFFFFF;
}

.btn-teal-enterprise:hover,
.btn-teal-enterprise:focus {
    background-color: #0B8B8A;
    border-color: #0B8B8A;
    color: #FFFFFF;
}

.badge-primary-soft {
    background-color: rgba(53, 70, 232, 0.12);
    color: var(--portal-primary);
}

.badge-teal-soft {
    background-color: rgba(14, 165, 164, 0.14);
    color: #0F766E;
}

.badge-purple-soft {
    background-color: rgba(109, 59, 209, 0.12);
    color: var(--portal-purple);
}

.text-purple-accent {
    color: var(--portal-purple);
}

.text-teal-accent {
    color: var(--portal-teal);
}

.recommendation-card {
    background-color: #F8FAFC;
    border: 1px solid rgba(14, 165, 164, 0.3) !important;
}

.similar-ticket-card {
    border-color: #E2E8F0 !important;
    transition: border-color 0.15s ease;
}

.similar-ticket-card:hover {
    border-color: rgba(53, 70, 232, 0.4) !important;
}

.ai-empty-icon {
    width: 48px;
    height: 48px;
    border-radius: 12px;
    background: rgba(109, 59, 209, 0.1);
    color: var(--portal-purple);
    font-size: 1.35rem;
    display: flex;
    align-items: center;
    justify-content: center;
}

.status-pill {
    border: 1px solid #E2E8F0;
    background-color: #F8FAFC;
}

.status-dot {
    width: 9px;
    height: 9px;
    border-radius: 50%;
    display: inline-block;
}

.status-online .status-dot {
    background-color: #16A34A;
}

.status-offline .status-dot {
    background-color: #D97706;
}

.status-checking .status-dot {
    background-color: var(--portal-primary);
}

@media (min-width: 992px) {
    .ai-sticky-pane {
        position: sticky;
        top: 1.25rem;
    }
}
'@

# ---------------------------------------------------------------------------
# Package into SmartSupport.zip (including hidden files like .gitignore)
# ---------------------------------------------------------------------------

if (Test-Path $ZipPath) {
    Remove-Item $ZipPath -Force
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($ProjectRoot, $ZipPath)

Write-Host "Done! Created:" -ForegroundColor Green
Write-Host "  Project folder : $ProjectRoot"
Write-Host "  Zip archive    : $ZipPath"
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  cd SmartSupport"
Write-Host "  dotnet restore"
Write-Host "  dotnet build"
Write-Host "  dotnet run --project src/SmartSupport.Web"