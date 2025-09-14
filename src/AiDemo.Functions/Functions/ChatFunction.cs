using System.IO;                           // ✅ for StreamReader
using System.Net;
using System.Text.Json;
using System.Threading.Tasks;
using AiDemo.Functions.Models;
using AiDemo.Functions.Services;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Http;
using Microsoft.Extensions.Logging;

namespace AiDemo.Functions.Functions
{
    public class ChatFunction
    {
        private readonly OpenAIChatService _svc;
        private readonly ILogger _logger;

        public ChatFunction(OpenAIChatService svc, ILoggerFactory loggerFactory)
        {
            _svc = svc;
            _logger = loggerFactory.CreateLogger<ChatFunction>();
        }

        [Function("Chat")]
        public async Task<HttpResponseData> Run(
            [HttpTrigger(AuthorizationLevel.Function, "post", Route = "chat")] HttpRequestData req)
        {
            var body = await new StreamReader(req.Body).ReadToEndAsync();
            var payload = JsonSerializer.Deserialize<ChatRequest>(body, new JsonSerializerOptions { PropertyNameCaseInsensitive = true })
                          ?? new ChatRequest { Prompt = body };

            _logger.LogInformation("Received chat request");
            var result = await _svc.ChatAsync(payload);

            var resp = req.CreateResponse(HttpStatusCode.OK);
            await resp.WriteAsJsonAsync(result);
            return resp;
        }
    }
}
