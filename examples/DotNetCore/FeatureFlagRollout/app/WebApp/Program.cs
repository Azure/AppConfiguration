using Azure.Identity;
using Azure.Monitor.OpenTelemetry.AspNetCore;
using Microsoft.FeatureManagement;
using WebApp;

var builder = WebApplication.CreateBuilder(args);

string endpoint = builder.Configuration["AppConfiguration:Endpoint"]
    ?? throw new InvalidOperationException("AppConfiguration:Endpoint isn't set. Start the app with run-app.ps1.");

// Load the Beta feature flag and the demo settings from App Configuration,
// and check for changes every 30 seconds.
builder.Configuration.AddAzureAppConfiguration(options =>
{
    options.Connect(new Uri(endpoint), new DefaultAzureCredential())
        .Select("Demo:*")
        .ConfigureRefresh(refresh => refresh.RegisterAll().SetRefreshInterval(TimeSpan.FromSeconds(30)))
        .UseFeatureFlags(featureFlags => featureFlags.SetRefreshInterval(TimeSpan.FromSeconds(30)));
});

builder.Services.AddAzureAppConfiguration();
builder.Services.AddHttpContextAccessor();
builder.Services.AddFeatureManagement()
    .WithTargeting<HeaderTargetingContextAccessor>();

// Send requests and feature flag evaluation events to Application Insights.
// Keep all telemetry, so that the guardrail alert sees every request.
var openTelemetry = builder.Services.AddOpenTelemetry();
openTelemetry.AddFeatureManagementProcessors();
openTelemetry.UseAzureMonitor(options =>
{
    options.TracesPerSecond = null;
    options.SamplingRatio = 1.0F;
    options.EnableTraceBasedLogsSampler = false;
});

var app = builder.Build();

app.UseAzureAppConfiguration();
app.UseMiddleware<TargetingHttpContextMiddleware>();

app.MapGet("/", async (IVariantFeatureManagerSnapshot featureManager, IConfiguration configuration, HttpContext context) =>
{
    bool beta = await featureManager.IsEnabledAsync("Beta", context.RequestAborted);
    context.Response.Headers["X-Beta"] = beta ? "On" : "Off";

    // Demo only: 1% of requests fail. When Demo:SimulateBug is true, 20% of Beta requests fail.
    bool bug = beta && configuration.GetValue<bool>("Demo:SimulateBug");

    if (Random.Shared.NextDouble() < (bug ? 0.2 : 0.01))
    {
        return Results.Problem("Something went wrong.");
    }

    return Results.Text(beta ? "Hello from Beta!" : "Hello!");
});

app.MapGet("/healthz", () => "OK");

app.Run();
