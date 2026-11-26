namespace SmartSupport.Web.Models;

public sealed class SimilarTicket
{
    public HistoricalTicket Ticket { get; init; } = new();
    public double Score { get; init; }
    public string SimilarityLabel { get; init; } = "Low";
}