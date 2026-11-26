using System.ComponentModel.DataAnnotations;

namespace SmartSupport.Web.Models;

public sealed class TicketDraft
{
    [Required(ErrorMessage = "Please enter a ticket title.")]
    [StringLength(160, ErrorMessage = "Title cannot exceed 160 characters.")]
    public string Title { get; set; } = string.Empty;

    [Required(ErrorMessage = "Please describe the issue.")]
    [StringLength(4000, ErrorMessage = "Description cannot exceed 4000 characters.")]
    public string Description { get; set; } = string.Empty;

    public string Category { get; set; } = string.Empty;
    public string Subcategory { get; set; } = string.Empty;
    public string ApplicationOrService { get; set; } = string.Empty;
    public string Environment { get; set; } = "Production";
    public string BusinessImpact { get; set; } = "Medium - Single user or minor workflow impact";
    public string Urgency { get; set; } = "Medium";
    public string TroubleshootingAttempted { get; set; } = string.Empty;

    public TicketDraft Clone() => new()
    {
        Title = Title,
        Description = Description,
        Category = Category,
        Subcategory = Subcategory,
        ApplicationOrService = ApplicationOrService,
        Environment = Environment,
        BusinessImpact = BusinessImpact,
        Urgency = Urgency,
        TroubleshootingAttempted = TroubleshootingAttempted
    };
}