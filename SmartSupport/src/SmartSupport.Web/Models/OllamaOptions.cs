namespace SmartSupport.Web.Models;

public sealed class OllamaOptions
{
    public const string SectionName = "Ollama";

    public string BaseUrl { get; set; } = "http://localhost:11434";
    public string ChatModel { get; set; } = "qwen2.5:1.5b";
    public string EmbeddingModel { get; set; } = "nomic-embed-text";
    public int RequestTimeoutSeconds { get; set; } = 120;
    public double MinimumSimilarityScore { get; set; } = 0.65;
    public int MaxDisplayedTickets { get; set; } = 5;
}