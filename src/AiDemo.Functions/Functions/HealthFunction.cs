using System.Net;
using System.Threading.Tasks;                    // ✅ add this
using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Http;

namespace AiDemo.Functions.Functions
{
    public class HealthFunction
    {
        [Function("Healthz")]
        public async Task<HttpResponseData> Run(
            [HttpTrigger(AuthorizationLevel.Anonymous, "get", Route = "healthz")] HttpRequestData req)
        {
            var resp = req.CreateResponse(HttpStatusCode.OK);
            await resp.WriteStringAsync("ok");
            return resp;
        }
    }
}
