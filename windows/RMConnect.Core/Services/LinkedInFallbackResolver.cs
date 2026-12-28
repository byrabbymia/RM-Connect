using System.Net;
using System.Net.Http;
using System.Text.Json;
using System.Text.RegularExpressions;
using RMConnect.Core.Models;

namespace RMConnect.Core.Services;

public sealed record LinkedInResolvedMedia(
    string Id,
    string Title,
    string? Uploader,
    string? ThumbnailUrl,
    string BestStreamUrl,
    IReadOnlyList<string> AllStreamUrls,
    string WebpageUrl
);

public static partial class LinkedInFallbackResolver
{
    private static readonly HttpClient HttpClient = new(new HttpClientHandler { AllowAutoRedirect = true })
    {
        Timeout = TimeSpan.FromSeconds(12)
    };

    public static bool IsLinkedInUrl(string? rawUrl)
    {
        if (string.IsNullOrWhiteSpace(rawUrl) || !Uri.TryCreate(rawUrl.Trim(), UriKind.Absolute, out var uri))
            return false;
        var host = (uri.Host ?? string.Empty).ToLowerInvariant();
        return host == "linkedin.com"
            || host.EndsWith(".linkedin.com", StringComparison.Ordinal)
            || host == "lnkd.in"
            || host.EndsWith(".lnkd.in", StringComparison.Ordinal);
    }

    public static bool IsLinkedInCdnStream(string? rawUrl)
    {
        if (string.IsNullOrWhiteSpace(rawUrl)) return false;
        var lower = rawUrl.ToLowerInvariant();
        return lower.Contains("licdn.com/dms/playback", StringComparison.Ordinal)
            || lower.Contains("dms.licdn.com/playlist/vid", StringComparison.Ordinal)
            || (lower.Contains("licdn.com/", StringComparison.Ordinal) &&
                (lower.Contains("/mp4-", StringComparison.Ordinal) || lower.Contains(".m3u8", StringComparison.Ordinal)));
    }

    public static async Task<LinkedInResolvedMedia?> ResolveAsync(
        string urlString,
        string? cookiesFilePath = null,
        string? referer = null,
        string? userAgent = null,
        CancellationToken ct = default)
    {
        var cleaned = (urlString ?? string.Empty).Trim();
        if (!IsLinkedInUrl(cleaned) || !Uri.TryCreate(cleaned, UriKind.Absolute, out var targetUri))
            return null;

        var ua = !string.IsNullOrWhiteSpace(userAgent)
            ? userAgent!
            : "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";

        var cookieHeader = CookieHeaderFromNetscapeFile(cookiesFilePath);
        var attempts = cookieHeader != null ? new[] { cookieHeader, null } : new string?[] { null };

        foreach (var header in attempts)
        {
            var resolved = await FetchAndParseAsync(targetUri, header, referer, ua, ct).ConfigureAwait(false);
            if (resolved != null) return resolved;
        }
        return null;
    }

    private static async Task<LinkedInResolvedMedia?> FetchAndParseAsync(
        Uri url,
        string? cookieHeader,
        string? referer,
        string userAgent,
        CancellationToken ct)
    {
        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Get, url);
            req.Headers.TryAddWithoutValidation("User-Agent", userAgent);
            req.Headers.TryAddWithoutValidation("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8");
            req.Headers.TryAddWithoutValidation("Accept-Language", "en-US,en;q=0.9");
            if (!string.IsNullOrWhiteSpace(referer))
                req.Headers.TryAddWithoutValidation("Referer", referer);
            if (!string.IsNullOrWhiteSpace(cookieHeader))
                req.Headers.TryAddWithoutValidation("Cookie", cookieHeader);

            using var resp = await HttpClient.SendAsync(req, ct).ConfigureAwait(false);
            if (!resp.IsSuccessStatusCode) return null;

            var html = await resp.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
            if (string.IsNullOrWhiteSpace(html)) return null;

            var resolvedUrl = resp.RequestMessage?.RequestUri?.ToString() ?? url.ToString();
            return ParseFromHtml(html, resolvedUrl);
        }
        catch
        {
            return null;
        }
    }

    public static LinkedInResolvedMedia? ParseFromHtml(string html, string sourceUrl)
    {
        var streams = ExtractRankedStreams(html);
        if (streams.Count == 0) return null;

        var rawTitle = FirstGroup(html, @"<meta[^>]+property=[""']og:title[""'][^>]+content=[""']([^""']+)[""']")
            ?? FirstGroup(html, @"<meta[^>]+content=[""']([^""']+)[""'][^>]+property=[""']og:title[""']")
            ?? FirstGroup(html, @"<title>([^<]+)</title>");

        var title = WebUtility.HtmlDecode(rawTitle ?? string.Empty)
            .Replace(" | LinkedIn", string.Empty, StringComparison.Ordinal)
            .Trim();

        var rawThumb = FirstGroup(html, @"<meta[^>]+property=[""']og:image[""'][^>]+content=[""']([^""']+)[""']")
            ?? FirstGroup(html, @"<meta[^>]+content=[""']([^""']+)[""'][^>]+property=[""']og:image[""']")
            ?? FirstGroup(html, @"data-poster-url=[""']([^""']+)[""']");

        var thumbUrl = !string.IsNullOrWhiteSpace(rawThumb)
            ? UnescapeUrlString(rawThumb)
            : null;

        var author = FirstGroup(html, @"""author""\s*:\s*\{[^}]*""name""\s*:\s*""([^""]+)""");
        var decodedAuthor = author != null ? WebUtility.HtmlDecode(author).Trim() : null;

        var videoId = FirstGroup(sourceUrl, @"(?:activity|ugcPost|share)[:\-](\d{10,})")
            ?? $"linkedin-{Math.Abs(streams[0].GetHashCode(StringComparison.Ordinal))}";

        return new LinkedInResolvedMedia(
            Id: videoId,
            Title: string.IsNullOrEmpty(title) ? "LinkedIn Video" : title,
            Uploader: decodedAuthor,
            ThumbnailUrl: thumbUrl,
            BestStreamUrl: streams[0],
            AllStreamUrls: streams,
            WebpageUrl: sourceUrl
        );
    }

    public static IReadOnlyList<string> ExtractRankedStreams(string html)
    {
        var normalized = html
            .Replace("&amp;", "&", StringComparison.Ordinal)
            .Replace("\\u0026", "&", StringComparison.Ordinal)
            .Replace("\\/", "/", StringComparison.Ordinal)
            .Replace("&quot;", "\"", StringComparison.Ordinal);

        var candidates = new List<(string Url, int Score)>();
        var seen = new HashSet<string>(StringComparer.Ordinal);

        void Consider(string? raw, int explicitBitrate = 0)
        {
            if (string.IsNullOrWhiteSpace(raw)) return;
            var trimmed = raw.Trim().Trim('"', '\'', '\\', ',', ';');
            if (!trimmed.StartsWith("https://", StringComparison.OrdinalIgnoreCase)) return;
            if (!IsPlayableLinkedInStreamCandidate(trimmed)) return;
            if (seen.Add(trimmed))
                candidates.Add((trimmed, ScoreStreamUrl(trimmed, explicitBitrate)));
        }

        foreach (Match m in DataSourcesRegex().Matches(html))
        {
            if (!m.Success || m.Groups.Count < 2) continue;
            var rawJson = m.Groups[1].Value
                .Replace("&quot;", "\"", StringComparison.Ordinal)
                .Replace("&amp;", "&", StringComparison.Ordinal);
            try
            {
                using var doc = JsonDocument.Parse(rawJson);
                if (doc.RootElement.ValueKind != JsonValueKind.Array) continue;
                foreach (var el in doc.RootElement.EnumerateArray())
                {
                    if (el.TryGetProperty("src", out var srcEl) && srcEl.ValueKind == JsonValueKind.String)
                    {
                        var br = 0;
                        if (el.TryGetProperty("data-bitrate", out var b1) && b1.ValueKind == JsonValueKind.Number)
                            b1.TryGetInt32(out br);
                        else if (el.TryGetProperty("bitrate", out var b2) && b2.ValueKind == JsonValueKind.Number)
                            b2.TryGetInt32(out br);
                        Consider(srcEl.GetString(), br);
                    }
                }
            }
            catch { }
        }

        foreach (Match m in LicdnStreamRegex().Matches(normalized))
        {
            if (m.Success) Consider(m.Value);
        }

        return candidates
            .OrderByDescending(c => c.Score)
            .Select(c => c.Url)
            .ToList();
    }

    private static bool IsPlayableLinkedInStreamCandidate(string url)
    {
        var lower = url.ToLowerInvariant();
        if (lower.Contains("/dms/image/", StringComparison.Ordinal)
            || lower.Contains("thumbnail", StringComparison.Ordinal)
            || lower.Contains(".jpg", StringComparison.Ordinal)
            || lower.Contains(".png", StringComparison.Ordinal)
            || lower.Contains(".webp", StringComparison.Ordinal)
            || lower.Contains(".vtt", StringComparison.Ordinal))
        {
            return false;
        }
        return lower.Contains("/playlist/vid/", StringComparison.Ordinal)
            || lower.Contains("/dms/playback/", StringComparison.Ordinal)
            || lower.Contains(".mp4", StringComparison.Ordinal)
            || lower.Contains(".m3u8", StringComparison.Ordinal);
    }

    private static int ScoreStreamUrl(string url, int explicitBitrate)
    {
        var lower = url.ToLowerInvariant();
        var score = explicitBitrate > 0 ? Math.Min(explicitBitrate / 1000, 10000) : 0;
        if (lower.Contains("1080p", StringComparison.Ordinal)) score += 50000;
        else if (lower.Contains("720p", StringComparison.Ordinal)) score += 40000;
        else if (lower.Contains("540p", StringComparison.Ordinal)) score += 30000;
        else if (lower.Contains("hls", StringComparison.Ordinal) || lower.Contains(".m3u8", StringComparison.Ordinal)) score += 35000;
        else if (lower.Contains("480p", StringComparison.Ordinal)) score += 20000;
        else if (lower.Contains("360p", StringComparison.Ordinal)) score += 10000;
        if (lower.Contains("/mp4-", StringComparison.Ordinal)) score += 1500;
        if (lower.Contains("ambisonics", StringComparison.Ordinal) || lower.Contains("audio", StringComparison.Ordinal)) score -= 5000;
        return score;
    }

    public static VideoMetadata SyntheticMetadata(LinkedInResolvedMedia resolved)
    {
        var has1080 = resolved.AllStreamUrls.Any(u => u.Contains("1080p", StringComparison.OrdinalIgnoreCase));
        var resLabel = has1080 ? "1080p HD" : "720p HD";
        var maxH = has1080 ? 1080 : 720;
        return new VideoMetadata(
            Id: resolved.Id,
            Title: resolved.Title,
            DurationSeconds: null,
            DurationDisplay: "VIDEO",
            ThumbnailUrl: resolved.ThumbnailUrl,
            Uploader: resolved.Uploader,
            Platform: "LinkedIn",
            ResolutionLabel: resLabel,
            WebpageUrl: resolved.WebpageUrl,
            IsLive: false,
            MaxHeight: maxH,
            Fps: null,
            VideoCodec: "H.264",
            AudioCodec: "AAC",
            EstimatedFilesizeText: null,
            ChapterCount: 0,
            AvailableResolutions: has1080 ? new[] { "1080p", "720p" } : new[] { "720p" }
        );
    }

    private static string? CookieHeaderFromNetscapeFile(string? path)
    {
        if (string.IsNullOrWhiteSpace(path) || !File.Exists(path)) return null;
        try
        {
            var pairs = new List<string>();
            foreach (var rawLine in File.ReadLines(path))
            {
                var line = rawLine.Trim();
                if (string.IsNullOrEmpty(line)) continue;
                string cleanLine;
                if (line.StartsWith("#HttpOnly_", StringComparison.Ordinal))
                    cleanLine = line["#HttpOnly_".Length..];
                else if (line.StartsWith('#'))
                    continue;
                else
                    cleanLine = line;

                var cols = cleanLine.Split('\t');
                if (cols.Length < 7) continue;
                var domain = cols[0].ToLowerInvariant();
                if (domain.Contains("linkedin.com", StringComparison.Ordinal) || domain.Contains("licdn.com", StringComparison.Ordinal))
                    pairs.Add($"{cols[5]}={cols[6]}");
            }
            return pairs.Count == 0 ? null : string.Join("; ", pairs);
        }
        catch
        {
            return null;
        }
    }

    private static string UnescapeUrlString(string raw) =>
        raw.Replace("&amp;", "&", StringComparison.Ordinal)
           .Replace("\\u0026", "&", StringComparison.Ordinal)
           .Replace("\\/", "/", StringComparison.Ordinal)
           .Trim();

    private static string? FirstGroup(string input, string pattern)
    {
        var m = Regex.Match(input, pattern, RegexOptions.IgnoreCase);
        return m.Success && m.Groups.Count > 1 ? m.Groups[1].Value : null;
    }

    [GeneratedRegex(@"data-sources\s*=\s*[""'](\[.*?\])[""']", RegexOptions.Singleline)]
    private static partial Regex DataSourcesRegex();

    [GeneratedRegex(@"https://[A-Za-z0-9.\-]*licdn\.com/(?:dms/(?:playback/)?vid|playlist/vid)[^\s""'<>\\]+")]
    private static partial Regex LicdnStreamRegex();
}
