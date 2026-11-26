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