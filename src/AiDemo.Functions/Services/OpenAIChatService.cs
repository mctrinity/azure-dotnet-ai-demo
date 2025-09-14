using System.Collections.Generic;           // ✅ for List<>
using System.Threading.Tasks;
using Azure.AI.OpenAI;
using AiDemo.Functions.Models;

namespace AiDemo.Functions.Services
{
    public class OpenAIChatService
    {
        private readonly string _deployment;
        private readonly OpenAIClient _client;

        public OpenAIChatService(string deployment, OpenAIClient client)
        {
            _deployment = deployment;
            _client = client;
        }

        public async Task<ChatResponse> ChatAsync(ChatRequest req)
        {
            // Build the messages collection per your SDK shape
            var messages = new List<ChatRequestMessage>();
            if (!string.IsNullOrEmpty(req.System))
            {
                messages.Add(new ChatRequestSystemMessage(req.System));
            }
            messages.Add(new ChatRequestUserMessage(req.Prompt));

            // Your SDK expects messages in the constructor
            var opts = new ChatCompletionsOptions(_deployment, messages)
            {
                Temperature = 0.2f,
                MaxTokens = req.MaxTokens ?? 256
            };

            var result = await _client.GetChatCompletionsAsync(opts);
            var choice = result.Value.Choices[0].Message;

            // In your SDK, Content is a string
            var text = choice.Content ?? string.Empty;

            return new ChatResponse
            {
                Output = text,
                Model = _deployment,
                PromptTokens = result.Value.Usage?.PromptTokens,
                CompletionTokens = result.Value.Usage?.CompletionTokens,
                TotalTokens = result.Value.Usage?.TotalTokens
            };
        }
    }
}
