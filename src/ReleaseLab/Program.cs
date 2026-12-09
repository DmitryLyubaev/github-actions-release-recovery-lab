var builder = WebApplication.CreateBuilder(args);
var activeSlotFile = builder.Configuration["LAB_ACTIVE_SLOT_FILE"];

if (string.IsNullOrEmpty(activeSlotFile))
{
    var app = builder.Build();
    var release = File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "release.txt")).Trim();
    var injectFailure = builder.Configuration["LAB_UNHEALTHY"] == "1";

    app.MapGet("/health", () => injectFailure
        ? Results.Text("unhealthy", statusCode: StatusCodes.Status503ServiceUnavailable)
        : Results.Text("healthy"));
    app.MapGet("/version", () => Results.Text(release));
    app.Run();
    return;
}

var knownGoodUrl = new Uri(builder.Configuration["LAB_KNOWN_GOOD_URL"]!);
var candidateUrl = new Uri(builder.Configuration["LAB_CANDIDATE_URL"]!);
builder.Services.AddHttpClient("slots", client => client.Timeout = TimeSpan.FromSeconds(2));

var gateway = builder.Build();
gateway.MapGet("/health", (IHttpClientFactory clients, CancellationToken cancellation) =>
    ForwardAsync(clients, "/health", cancellation));
gateway.MapGet("/version", (IHttpClientFactory clients, CancellationToken cancellation) =>
    ForwardAsync(clients, "/version", cancellation));
gateway.Run();

async Task<IResult> ForwardAsync(IHttpClientFactory clients, string path, CancellationToken cancellation)
{
    var activeSlot = (await File.ReadAllTextAsync(activeSlotFile, cancellation)).Trim();
    var slotUrl = activeSlot switch
    {
        "known-good" => knownGoodUrl,
        "candidate" => candidateUrl,
        _ => null
    };

    if (slotUrl is null)
    {
        return Results.Text("unknown slot", statusCode: StatusCodes.Status503ServiceUnavailable);
    }

    using var client = clients.CreateClient("slots");
    using var response = await client.GetAsync(new Uri(slotUrl, path), cancellation);
    var body = await response.Content.ReadAsStringAsync(cancellation);
    return Results.Text(body, statusCode: (int)response.StatusCode);
}
