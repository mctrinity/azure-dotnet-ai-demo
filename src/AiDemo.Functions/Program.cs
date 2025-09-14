using DotNetEnv;  // ✅ new
using System;
using Azure;
using Azure.AI.OpenAI;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using AiDemo.Functions.Services;

Env.Load(); // ✅ this loads .env into Environment variables

var host = new HostBuilder()
    .ConfigureAppConfiguration((ctx, config) =>
    {
        config.AddJsonFile("appsettings.json", optional: true, reloadOnChange: true)
              .AddEnvironmentVariables();
    })
    .ConfigureFunctionsWorkerDefaults()
    .ConfigureServices((ctx, services) =>
    {
        var cfg = ctx.Configuration;
        string endpoint = cfg["OpenAI:Endpoint"] ?? string.Empty;
        string key = cfg["OpenAI:ApiKey"] ?? string.Empty;
        string deployment = cfg["OpenAI:Deployment"] ?? "gpt-4o-mini";

        if (string.IsNullOrEmpty(endpoint) || string.IsNullOrEmpty(key))
            throw new InvalidOperationException("Please set OpenAI:Endpoint and OpenAI:ApiKey");

        var client = new OpenAIClient(new Uri(endpoint), new AzureKeyCredential(key));
        services.AddSingleton(client);
        services.AddSingleton(new OpenAIChatService(deployment, client));
    })
    .Build();

await host.RunAsync();
