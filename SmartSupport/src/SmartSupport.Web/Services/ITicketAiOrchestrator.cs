using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public interface ITicketAiOrchestrator
{
    Task<bool> CheckHealthAsync(CancellationToken cancellationToken);

    Task<AiPaneState> AnalyzeAndRecommendAsync(
        TicketDraft draft,
        CancellationToken cancellationToken);
}