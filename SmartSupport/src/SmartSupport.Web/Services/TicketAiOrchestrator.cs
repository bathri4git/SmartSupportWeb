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