using System.Security.Claims;
using Azure.Identity;
using Azure.Monitor.OpenTelemetry.AspNetCore;
using Microsoft.FeatureManagement;
using OpenTelemetry;

var builder = WebApplication.CreateBuilder(args);

string? endpoint = builder.Configuration["AZURE_APPCONFIGURATION_ENDPOINT"];
string? connectionString = builder.Configuration["APPLICATIONINSIGHTS_CONNECTION_STRING"];

if (string.IsNullOrEmpty(endpoint) || string.IsNullOrEmpty(connectionString))
{
    throw new InvalidOperationException("Set AZURE_APPCONFIGURATION_ENDPOINT and APPLICATIONINSIGHTS_CONNECTION_STRING in appsettings.json or as environment variables.");
}

// Load the Beta feature flag, and check for changes every 30 seconds.
builder.Configuration.AddAzureAppConfiguration(options =>
{
    options.Connect(new Uri(endpoint), new DefaultAzureCredential())
        .UseFeatureFlags(featureFlags => featureFlags.SetRefreshInterval(TimeSpan.FromSeconds(30)));
});

builder.Services.AddAzureAppConfiguration();
builder.Services.AddFeatureManagement()
    .WithTargeting();

// Send requests and feature flag evaluation events to Application Insights.
var openTelemetry = builder.Services.AddOpenTelemetry();
openTelemetry.AddFeatureManagementProcessors();
openTelemetry.UseAzureMonitor(options =>
{
    options.ConnectionString = connectionString;
    // Demo only: keep all requests. The default sampling keeps too few of 10 requests a second for the alert.
    options.TracesPerSecond = null;
    options.SamplingRatio = 1.0F;
});

var app = builder.Build();

app.UseAzureAppConfiguration();

// Demo only: signs in the simulated user from the X-User-Id header, so that targeting can tell users apart.
app.Use((context, next) =>
{
    context.User = new ClaimsPrincipal(new ClaimsIdentity([new Claim(ClaimTypes.Name, context.Request.Headers["X-User-Id"].ToString())], "Demo"));
    return next(context);
});

app.MapGet("/", async (IVariantFeatureManagerSnapshot featureManager, HttpContext context) =>
{
    bool beta = await featureManager.IsEnabledAsync("Beta", context.RequestAborted);
    context.Response.Headers["X-Beta"] = beta ? "On" : "Off";

    // Demo only: the Beta feature has a bug that fails 20% of its requests.
    return beta && Random.Shared.NextDouble() < 0.2
        ? Results.StatusCode(StatusCodes.Status500InternalServerError)
        : Results.Text(beta ? "Hello from Beta!" : "Hello!");
});

app.Lifetime.ApplicationStarted.Register(() => _ = SimulateUsersAsync(app.Lifetime.ApplicationStopping));

app.Run("http://localhost:5080");

// Demo only: 2,000 users send 10 requests a second. Every 30 seconds, prints how many requests got Beta and how many failed.
async Task SimulateUsersAsync(CancellationToken stoppingToken)
{
    // Don't send telemetry for these calls. The app still sends telemetry for the requests that it receives.
    using var noTelemetry = SuppressInstrumentationScope.Begin();
    using var http = new HttpClient { BaseAddress = new Uri("http://localhost:5080") };
    using var timer = new PeriodicTimer(TimeSpan.FromMilliseconds(100));
    var counts = new int[4]; // Requests with Beta, failures with Beta, requests without Beta, failures without Beta
    var nextReport = DateTime.Now.AddSeconds(30);

    Console.WriteLine("Simulating 2,000 users. Results every 30 seconds. Press Ctrl+C to stop.");

    while (!stoppingToken.IsCancellationRequested && await timer.WaitForNextTickAsync())
    {
        _ = SendRequestAsync($"user-{Random.Shared.Next(2000)}");

        if (DateTime.Now >= nextReport)
        {
            int[] c = Interlocked.Exchange(ref counts, new int[4]);
            Console.WriteLine($"[{DateTime.Now:T}] Beta: {c[0]} of {c[0] + c[2]} requests. Failed: {Percent(c[1], c[0])} with Beta, {Percent(c[3], c[2])} without.");
            nextReport = nextReport.AddSeconds(30);
        }
    }

    async Task SendRequestAsync(string userId)
    {
        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, "/");
            request.Headers.Add("X-User-Id", userId);
            using HttpResponseMessage response = await http.SendAsync(request);

            int i = response.Headers.TryGetValues("X-Beta", out var beta) && beta.First() == "On" ? 0 : 2;
            Interlocked.Increment(ref counts[i]);

            if (!response.IsSuccessStatusCode)
            {
                Interlocked.Increment(ref counts[i + 1]);
            }
        }
        catch (HttpRequestException)
        {
            // The app is stopping.
        }
    }

    static string Percent(int part, int total) => total == 0 ? "n/a" : $"{100.0 * part / total:F1}%";
}
