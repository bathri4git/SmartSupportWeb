using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public interface ISimilarTicketService
{
    Task<IReadOnlyList<SimilarTicket>> FindSimilarTicketsAsync(
        TicketDraft draft,
        CancellationToken cancellationToken);
}