namespace AiDemo.Functions.Models
{
    public class ChatRequest
    {
        public string Prompt { get; set; } = string.Empty;
        public string? System { get; set; }
        public int? MaxTokens { get; set; }
    }
}
