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