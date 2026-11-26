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