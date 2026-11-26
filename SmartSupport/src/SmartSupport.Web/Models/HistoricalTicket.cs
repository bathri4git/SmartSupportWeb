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