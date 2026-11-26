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