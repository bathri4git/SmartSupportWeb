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