namespace SmartSupport.Web.Models;

public sealed class ResolutionRecommendation
{
    public string Title { get; set; } = string.Empty;
    public string Reason { get; set; } = string.Empty;
    public List<string> Steps { get; set; } = [];
    public string RiskLevel { get; set; } = "Low";
    public bool RequiresAdminAccess { get; set; }
    public bool RequiresRestart { get; set; }
    public List<string> SourceReferences { get; set; } = [];
}