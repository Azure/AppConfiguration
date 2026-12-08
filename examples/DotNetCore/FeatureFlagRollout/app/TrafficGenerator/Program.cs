// Demo only: sends requests to the web app on behalf of 2,000 users. Every 30 seconds,
// it prints how many requests got the Beta feature and how many requests failed.

string baseAddress = args.ElementAtOrDefault(0) ?? "http://localhost:5080";
int requestsPerSecond = int.Parse(args.ElementAtOrDefault(1) ?? "10");
const int UserCount = 2000;

using var http = new HttpClient { BaseAddress = new Uri(baseAddress), Timeout = TimeSpan.FromSeconds(10) };
var counts = new RequestCounts();

using var cts = new CancellationTokenSource();
Console.CancelKeyPress += (_, e) =>
{
    e.Cancel = true;
    cts.Cancel();
};

Console.WriteLine($"Sending {requestsPerSecond} requests per second from {UserCount} users to {baseAddress}. Results every 30 seconds.");

Task reporter = ReportAsync(cts.Token);
using var timer = new PeriodicTimer(TimeSpan.FromSeconds(1.0 / requestsPerSecond));

try
{
    while (await timer.WaitForNextTickAsync(cts.Token))
    {
        _ = SendAsync($"user-{Random.Shared.Next(UserCount)}");
    }
}
catch (OperationCanceledException)
{
}

await reporter;

async Task SendAsync(string userId)
{
    try
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, "/");
        request.Headers.Add("X-User-Id", userId);

        using HttpResponseMessage response = await http.SendAsync(request);
        bool beta = response.Headers.TryGetValues("X-Beta", out IEnumerable<string>? values) && values.First() == "On";

        counts.Add(beta, failed: !response.IsSuccessStatusCode);
    }
    catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
    {
        counts.AddUnreachable();
    }
}

async Task ReportAsync(CancellationToken cancellationToken)
{
    using var reportTimer = new PeriodicTimer(TimeSpan.FromSeconds(30));

    try
    {
        while (await reportTimer.WaitForNextTickAsync(cancellationToken))
        {
            Console.WriteLine($"[{DateTime.Now:HH:mm:ss}] {counts.TakeSummary()}");
        }
    }
    catch (OperationCanceledException)
    {
    }
}

sealed class RequestCounts
{
    private readonly Lock _lock = new();
    private int _beta, _betaFailed, _other, _otherFailed, _unreachable;

    public void Add(bool beta, bool failed)
    {
        lock (_lock)
        {
            if (beta)
            {
                _beta++;
                _betaFailed += failed ? 1 : 0;
            }
            else
            {
                _other++;
                _otherFailed += failed ? 1 : 0;
            }
        }
    }

    public void AddUnreachable()
    {
        lock (_lock)
        {
            _unreachable++;
        }
    }

    // Returns a summary like "Beta: 31 of 300 requests (10%). Errors: 19.4% with Beta, 1.1% without."
    // and resets the counts.
    public string TakeSummary()
    {
        lock (_lock)
        {
            int total = _beta + _other;
            string summary = $"Beta: {_beta} of {total} requests ({Rate(_beta, total, "F0")}). " +
                $"Errors: {Rate(_betaFailed, _beta, "F1")} with Beta, {Rate(_otherFailed, _other, "F1")} without.";

            if (_unreachable > 0)
            {
                summary += $" Couldn't reach the app: {_unreachable} requests.";
            }

            _beta = _betaFailed = _other = _otherFailed = _unreachable = 0;

            return summary;
        }
    }

    private static string Rate(int part, int total, string format) =>
        total == 0 ? "n/a" : (100.0 * part / total).ToString(format) + "%";
}
