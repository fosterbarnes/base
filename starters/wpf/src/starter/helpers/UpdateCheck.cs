using System.Net;
using System.Net.Http;
using System.Text.Json;

namespace Starter.Helpers;

/// <summary>Asks GitHub for the version of the latest release. Downloads and installs nothing.</summary>
internal static class UpdateCheck
{
    public const string ReleasePage = "https://github.com/fosterbarnes/starter/releases/latest";

    private const string _URL = "https://api.github.com/repos/fosterbarnes/starter/releases/latest";

    private static readonly HttpClient _client = new(new HttpClientHandler { AllowAutoRedirect = false })
    {
        Timeout = TimeSpan.FromSeconds(10),
        MaxResponseContentBufferSize = 1024 * 1024
    };

    /// <summary>The newer version, or null when this one is current. Throws with a message for the user.</summary>
    public static async Task<Version?> FindNewer(Version current)
    {
        var url = _URL;
#if DEBUG
        // Lets a test answer in place of GitHub.
        url = Environment.GetEnvironmentVariable("APP_UPDATE_URL") ?? url;
#endif
        using var request = new HttpRequestMessage(HttpMethod.Get, url);
        // GitHub needs a user agent. It says nothing about the user or the PC.
        request.Headers.UserAgent.ParseAdd("starter");
        request.Headers.Accept.ParseAdd("application/vnd.github+json");
        try
        {
            using var response = await _client.SendAsync(request);
            if (response.StatusCode == HttpStatusCode.NotFound)
                throw new UpdateException("Nothing has been released yet.");
            if (response.StatusCode is HttpStatusCode.Forbidden or HttpStatusCode.TooManyRequests)
                throw new UpdateException("GitHub is limiting requests. Try again later.");
            if (response.StatusCode != HttpStatusCode.OK)
                throw new UpdateException($"GitHub answered with error {(int)response.StatusCode}.");

            using var release = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
            var tag = release.RootElement.GetProperty("tag_name").GetString();
            if (!Version.TryParse(tag?.TrimStart('v'), out var latest))
                throw new UpdateException("The latest release has no version number.");
            return latest > current ? latest : null;
        }
        catch (Exception e) when (e is HttpRequestException or TaskCanceledException)
        {
            throw new UpdateException("GitHub could not be reached.");
        }
        catch (Exception e) when (e is JsonException or KeyNotFoundException or InvalidOperationException)
        {
            throw new UpdateException("GitHub sent an unexpected answer.");
        }
    }
}

internal sealed class UpdateException(string message) : Exception(message);
