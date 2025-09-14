namespace AiDemo.Functions.Models
{
    public class ChatResponse
    {
        public string Output { get; set; } = string.Empty;
        public string Model { get; set; } = string.Empty;
        public double? PromptTokens { get; set; }
        public double? CompletionTokens { get; set; }
        public double? TotalTokens { get; set; }
    }
}
