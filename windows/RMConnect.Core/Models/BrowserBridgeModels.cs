using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Text;
using System.Text.Json.Serialization;
using System.Text.RegularExpressions;
using RMConnect.Core.Services;

namespace RMConnect.Core.Models;

public enum BrowserGrabAction
{
    Download,
    Preview,
    Thumbnail
}

public static class BrowserGrabActionExtensions
{
    public static string WireValue(this BrowserGrabAction action) => action switch
    {
        BrowserGrabAction.Preview => "preview",
        BrowserGrabAction.Thumbnail => "thumbnail",
        _ => "download"
    };

    public static BrowserGrabAction? FromWireValue(string? raw) => raw?.Trim().ToLowerInvariant() switch
    {
        "download" => BrowserGrabAction.Download,
        "preview" => BrowserGrabAction.Preview,
        "thumbnail" or "thumb" => BrowserGrabAction.Thumbnail,
        _ => null
    };
}

public sealed class BrowserCookieItem
{
    [JsonPropertyName("domain")]
    public string Domain { get; set; } = string.Empty;

    [JsonPropertyName("path")]
    public string Path { get; set; } = "/";

    [JsonPropertyName("secure")]
    public bool Secure { get; set; } = true;

    [JsonPropertyName("expirationDate")]
    public double? ExpirationDate { get; set; }

    [JsonPropertyName("name")]
    public string Name { get; set; } = string.Empty;

    [JsonPropertyName("value")]
    public string Value { get; set; } = string.Empty;

    [JsonPropertyName("httpOnly")]
    public bool? HttpOnly { get; set; }
}

public sealed class BrowserGrabRequest
{
    [JsonPropertyName("url")]
    public string Url { get; set; } = string.Empty;

    [JsonPropertyName("preset")]
    public string? PresetRaw { get; set; }

    [JsonIgnore]
    public FormatPreset? Preset => FormatPresetExtensions.FromWireValue(PresetRaw);

    [JsonPropertyName("autoStart")]
    public bool? AutoStart { get; set; } = true;

    [JsonPropertyName("action")]
    public string? ActionRaw { get; set; }

    [JsonIgnore]
    public BrowserGrabAction ResolvedAction
    {
        get
        {
            if (BrowserGrabActionExtensions.FromWireValue(ActionRaw) is { } explicitAction)
                return explicitAction;
            return (AutoStart ?? true) ? BrowserGrabAction.Download : BrowserGrabAction.Preview;
        }
    }

    [JsonPropertyName("source")]
    public string? Source { get; set; }

    [JsonPropertyName("browserName")]
    public string? BrowserName { get; set; }

    [JsonPropertyName("cookies")]
    public List<BrowserCookieItem>? Cookies { get; set; }

    [JsonPropertyName("referer")]
    public string? Referer { get; set; }

    [JsonPropertyName("userAgent")]
    public string? UserAgent { get; set; }

    [JsonPropertyName("pageTitle")]
    public string? PageTitle { get; set; }

    [JsonPropertyName("fallbackStreams")]
    public List<string>? FallbackStreams { get; set; }
}

public sealed class QueuedGrabRequest : INotifyPropertyChanged
{
    private string? _pageTitle;
    private string? _thumbnailUrl;
    private string? _platform;
    private byte[]? _thumbnailBytes;

    public Guid Id { get; }
    public string Url { get; }
    public FormatPreset Preset { get; }
    public string SourceLabel { get; }
    public string? ExtensionCookiesPath { get; }
    public int ExtensionCookieCount { get; }
    public string? ExtensionBrowserName { get; }
    public string? Referer { get; }
    public string? UserAgent { get; }
    public IReadOnlyList<string>? FallbackStreams { get; }
    public VideoMetadata? CachedMetadata { get; set; }

    public string? PageTitle
    {
        get => _pageTitle;
        set
        {
            if (_pageTitle != value)
            {
                _pageTitle = value;
                OnPropertyChanged();
                OnPropertyChanged(nameof(DisplayTitle));
            }
        }
    }

    public string? ThumbnailUrl
    {
        get => _thumbnailUrl;
        set
        {
            if (_thumbnailUrl != value)
            {
                _thumbnailUrl = value;
                OnPropertyChanged();
            }
        }
    }

    public string? Platform
    {
        get => _platform;
        set
        {
            if (_platform != value)
            {
                _platform = value;
                OnPropertyChanged();
                OnPropertyChanged(nameof(DisplayPlatform));
            }
        }
    }

    public byte[]? ThumbnailBytes
    {
        get => _thumbnailBytes;
        set
        {
            if (!ReferenceEquals(_thumbnailBytes, value))
            {
                _thumbnailBytes = value;
                OnPropertyChanged();
                OnPropertyChanged(nameof(HasThumbnail));
            }
        }
    }

    public string DisplayTitle => !string.IsNullOrWhiteSpace(PageTitle) ? PageTitle! : Url;
    public string DisplayPlatform => !string.IsNullOrWhiteSpace(Platform) ? Platform! : QuickPlatformName(Url);
    public string PresetShortLabel => Preset.ShortLabel();
    public bool HasThumbnail => ThumbnailBytes is { Length: > 0 };

    public event PropertyChangedEventHandler? PropertyChanged;

    public QueuedGrabRequest(
        Guid id,
        string url,
        FormatPreset preset,
        string sourceLabel,
        string? extensionCookiesPath = null,
        int extensionCookieCount = 0,
        string? extensionBrowserName = null,
        string? referer = null,
        string? userAgent = null,
        string? pageTitle = null,
        IReadOnlyList<string>? fallbackStreams = null,
        string? thumbnailUrl = null,
        string? platform = null,
        VideoMetadata? cachedMetadata = null)
    {
        Id = id;
        Url = url;
        Preset = preset;
        SourceLabel = sourceLabel;
        ExtensionCookiesPath = extensionCookiesPath;
        ExtensionCookieCount = extensionCookieCount;
        ExtensionBrowserName = extensionBrowserName;
        Referer = referer;
        UserAgent = userAgent;
        FallbackStreams = fallbackStreams;
        _pageTitle = pageTitle;
        _thumbnailUrl = thumbnailUrl ?? QuickThumbnailUrl(url);
        _platform = platform ?? QuickPlatformName(url);
        CachedMetadata = cachedMetadata;
    }

    public static string? QuickThumbnailUrl(string url)
    {
        if (!Uri.TryCreate(url?.Trim(), UriKind.Absolute, out var uri))
            return null;

        var host = (uri.Host ?? string.Empty).ToLowerInvariant();
        if (host.EndsWith("youtu.be", StringComparison.Ordinal))
        {
            var id = uri.AbsolutePath.Trim('/');
            if (IsValidYouTubeId(id))
                return $"https://i.ytimg.com/vi/{id}/hqdefault.jpg";
        }
        else if (host.Contains("youtube.com", StringComparison.Ordinal))
        {
            var queryId = ExtractQueryParam(uri.Query, "v");
            if (IsValidYouTubeId(queryId))
                return $"https://i.ytimg.com/vi/{queryId}/hqdefault.jpg";

            var parts = uri.AbsolutePath.Split('/', StringSplitOptions.RemoveEmptyEntries);
            if (parts.Length >= 2 && (parts[0] is "shorts" or "embed" or "live") && IsValidYouTubeId(parts[1]))
                return $"https://i.ytimg.com/vi/{parts[1]}/hqdefault.jpg";
        }
        return null;
    }

    public static string QuickPlatformName(string url)
    {
        if (!Uri.TryCreate(url?.Trim(), UriKind.Absolute, out var uri))
            return "Web";
        var host = (uri.Host ?? string.Empty).ToLowerInvariant();
        if (host.Contains("youtube.com") || host.Contains("youtu.be")) return "YouTube";
        if (host.Contains("instagram.com")) return "Instagram";
        if (host.Contains("tiktok.com")) return "TikTok";
        if (host.Contains("facebook.com") || host.Contains("fb.watch")) return "Facebook";
        if (host.Contains("linkedin.com") || host.Contains("lnkd.in") || host.Contains("licdn.com")) return "LinkedIn";
        if (host == "x.com" || host.EndsWith(".x.com") || host.Contains("twitter.com")) return "X";
        if (host.Contains("threads.net") || host.Contains("threads.com")) return "Threads";
        if (host.Contains("reddit.com")) return "Reddit";
        if (host.Contains("vimeo.com")) return "Vimeo";
        if (host.Contains("twitch.tv")) return "Twitch";
        if (uri.AbsolutePath.Contains(".m3u8", StringComparison.OrdinalIgnoreCase)) return "HLS Stream";
        if (host.StartsWith("www.", StringComparison.Ordinal)) host = host[4..];
        return string.IsNullOrEmpty(host) ? "Web" : host;
    }

    private static bool IsValidYouTubeId(string? value) =>
        !string.IsNullOrEmpty(value) && value.Length == 11 && Regex.IsMatch(value, "^[A-Za-z0-9_-]{11}$");

    private static string? ExtractQueryParam(string query, string key)
    {
        if (string.IsNullOrEmpty(query)) return null;
        foreach (var part in query.TrimStart('?').Split('&', StringSplitOptions.RemoveEmptyEntries))
        {
            var idx = part.IndexOf('=');
            if (idx <= 0) continue;
            if (string.Equals(Uri.UnescapeDataString(part[..idx]), key, StringComparison.OrdinalIgnoreCase))
                return Uri.UnescapeDataString(part[(idx + 1)..]);
        }
        return null;
    }

    private void OnPropertyChanged([CallerMemberName] string? prop = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(prop));
}

public sealed class BridgeQueueItemSummary
{
    [JsonPropertyName("id")]
    public string Id { get; set; } = string.Empty;

    [JsonPropertyName("url")]
    public string Url { get; set; } = string.Empty;

    [JsonPropertyName("title")]
    public string Title { get; set; } = string.Empty;

    [JsonPropertyName("thumbnailURL")]
    public string? ThumbnailUrl { get; set; }

    [JsonPropertyName("preset")]
    public string Preset { get; set; } = string.Empty;

    [JsonPropertyName("platform")]
    public string? Platform { get; set; }

    [JsonPropertyName("source")]
    public string Source { get; set; } = string.Empty;
}

public sealed class BridgeHealthResponse
{
    [JsonPropertyName("ok")]
    public bool Ok { get; set; }

    [JsonPropertyName("app")]
    public string App { get; set; } = "RM Connect";

    [JsonPropertyName("version")]
    public string Version { get; set; } = "3.2.0";

    [JsonPropertyName("port")]
    public int Port { get; set; }

    [JsonPropertyName("stage")]
    public string Stage { get; set; } = "idle";

    [JsonPropertyName("percent")]
    public double Percent { get; set; }

    [JsonPropertyName("activeURL")]
    public string? ActiveUrl { get; set; }

    [JsonPropertyName("activeTitle")]
    public string? ActiveTitle { get; set; }

    [JsonPropertyName("activeThumbnailURL")]
    public string? ActiveThumbnailUrl { get; set; }

    [JsonPropertyName("speedText")]
    public string? SpeedText { get; set; }

    [JsonPropertyName("etaText")]
    public string? EtaText { get; set; }

    [JsonPropertyName("queueCount")]
    public int QueueCount { get; set; }

    [JsonPropertyName("queueItems")]
    public List<BridgeQueueItemSummary>? QueueItems { get; set; }

    [JsonPropertyName("ytDlpAvailable")]
    public bool YtDlpAvailable { get; set; }

    [JsonPropertyName("ffmpegAvailable")]
    public bool FfmpegAvailable { get; set; }

    [JsonPropertyName("supportsExtensionCookies")]
    public bool SupportsExtensionCookies { get; set; } = true;
}

public sealed class BridgeGrabResponse
{
    [JsonPropertyName("ok")]
    public bool Ok { get; set; }

    [JsonPropertyName("accepted")]
    public bool Accepted { get; set; }

    [JsonPropertyName("queued")]
    public bool Queued { get; set; }

    [JsonPropertyName("queuePosition")]
    public int QueuePosition { get; set; }

    [JsonPropertyName("url")]
    public string Url { get; set; } = string.Empty;

    [JsonPropertyName("preset")]
    public string Preset { get; set; } = "bestMP4";

    [JsonPropertyName("action")]
    public string Action { get; set; } = "download";

    [JsonPropertyName("cookiesSynced")]
    public int CookiesSynced { get; set; }

    [JsonPropertyName("message")]
    public string Message { get; set; } = string.Empty;
}

public sealed class BridgeQueueActionRequest
{
    [JsonPropertyName("action")]
    public string Action { get; set; } = string.Empty;

    [JsonPropertyName("id")]
    public string? Id { get; set; }
}

public sealed class BridgeBatchGrabRequest
{
    [JsonPropertyName("urls")]
    public List<string> Urls { get; set; } = new();

    [JsonPropertyName("preset")]
    public string? PresetRaw { get; set; }

    [JsonIgnore]
    public FormatPreset? Preset => FormatPresetExtensions.FromWireValue(PresetRaw);

    [JsonPropertyName("source")]
    public string? Source { get; set; }

    [JsonPropertyName("browserName")]
    public string? BrowserName { get; set; }
}

public sealed class BridgeBatchGrabResponse
{
    [JsonPropertyName("ok")]
    public bool Ok { get; set; }

    [JsonPropertyName("addedCount")]
    public int AddedCount { get; set; }

    [JsonPropertyName("queueCount")]
    public int QueueCount { get; set; }

    [JsonPropertyName("message")]
    public string Message { get; set; } = string.Empty;
}

public static class RMDeepLink
{
    public const string Scheme = "rmconnect";
    public static readonly string[] SupportedSchemes = { "rmconnect", "izzvideo", "editsgrab" };

    public static BrowserGrabRequest? Parse(string rawUri)
    {
        if (!Uri.TryCreate(rawUri?.Trim(), UriKind.Absolute, out var uri))
            return null;

        if (!SupportedSchemes.Any(s => string.Equals(uri.Scheme, s, StringComparison.OrdinalIgnoreCase)))
            return null;

        var host = (uri.Host ?? string.Empty).ToLowerInvariant();
        var path = (uri.AbsolutePath ?? string.Empty).ToLowerInvariant();
        var isGrabRoute = string.IsNullOrEmpty(host) || host == "grab" || path == "/grab" || string.IsNullOrEmpty(path);
        if (!isGrabRoute) return null;

        var query = ParseQueryString(uri.Query);
        var rawTarget = GetQuery(query, "url") ?? GetQuery(query, "u");
        if (string.IsNullOrWhiteSpace(rawTarget)) return null;

        var normalizedTarget = YTDLPParser.NormalizedUrlString(rawTarget);
        if (!YTDLPParser.IsValidSupportedUrl(normalizedTarget)) return null;

        var presetRaw = GetQuery(query, "preset") ?? GetQuery(query, "format");
        var preset = FormatPresetExtensions.FromWireValue(presetRaw);
        var actionRaw = GetQuery(query, "action") ?? GetQuery(query, "mode");
        var explicitAction = BrowserGrabActionExtensions.FromWireValue(actionRaw);
        var autoStart = explicitAction == BrowserGrabAction.Preview
            ? false
            : explicitAction == BrowserGrabAction.Thumbnail
            ? true
            : ParseBool(GetQuery(query, "autostart") ?? GetQuery(query, "auto"), true);
        var source = GetQuery(query, "source") ?? "url-scheme";
        var browserName = GetQuery(query, "browser");
        var referer = GetQuery(query, "referer") ?? GetQuery(query, "ref");
        var pageTitle = GetQuery(query, "title");

        return new BrowserGrabRequest
        {
            Url = normalizedTarget,
            PresetRaw = preset?.WireValue(),
            AutoStart = autoStart,
            ActionRaw = explicitAction?.WireValue(),
            Source = source,
            BrowserName = browserName,
            Referer = referer,
            PageTitle = pageTitle
        };
    }

    public static string? MakeUrl(string targetUrl, FormatPreset? preset = null, bool autoStart = true, BrowserGrabAction? action = null, string? source = null)
    {
        if (string.IsNullOrWhiteSpace(targetUrl)) return null;
        var sb = new StringBuilder();
        sb.Append(Scheme).Append("://grab?url=").Append(Uri.EscapeDataString(targetUrl));
        if (preset.HasValue)
        {
            sb.Append("&preset=").Append(Uri.EscapeDataString(preset.Value.WireValue()));
        }
        if (action.HasValue && action.Value != BrowserGrabAction.Download)
        {
            sb.Append("&action=").Append(Uri.EscapeDataString(action.Value.WireValue()));
        }
        sb.Append("&autostart=").Append(autoStart ? "1" : "0");
        if (!string.IsNullOrEmpty(source))
        {
            sb.Append("&source=").Append(Uri.EscapeDataString(source));
        }
        return sb.ToString();
    }

    private static Dictionary<string, string> ParseQueryString(string query)
    {
        var dict = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        if (string.IsNullOrEmpty(query)) return dict;
        var trimmed = query.StartsWith('?') ? query[1..] : query;
        foreach (var pair in trimmed.Split('&', StringSplitOptions.RemoveEmptyEntries))
        {
            var idx = pair.IndexOf('=');
            if (idx < 0)
            {
                var k = Uri.UnescapeDataString(pair.Replace('+', ' '));
                dict[k] = string.Empty;
            }
            else
            {
                var k = Uri.UnescapeDataString(pair[..idx].Replace('+', ' '));
                var v = Uri.UnescapeDataString(pair[(idx + 1)..].Replace('+', ' '));
                dict[k] = v;
            }
        }
        return dict;
    }

    private static string? GetQuery(Dictionary<string, string> query, string key) =>
        query.TryGetValue(key, out var val) ? val : null;

    private static bool ParseBool(string? raw, bool defaultValue)
    {
        if (string.IsNullOrWhiteSpace(raw)) return defaultValue;
        return raw.Trim().ToLowerInvariant() switch
        {
            "0" or "false" or "no" or "off" => false,
            "1" or "true" or "yes" or "on" => true,
            _ => defaultValue
        };
    }
}

public static class NetscapeCookieWriter
{
    public static string SanitizedField(string? raw)
    {
        if (string.IsNullOrEmpty(raw)) return string.Empty;
        return raw.Replace("\r", string.Empty)
                  .Replace("\n", string.Empty)
                  .Replace("\t", string.Empty)
                  .Replace("\0", string.Empty);
    }

    public static (string Content, int Count) Format(IEnumerable<BrowserCookieItem> cookies)
    {
        var lines = new List<string>
        {
            "# Netscape HTTP Cookie File",
            "# Generated locally by RM Connect Browser Integration",
            string.Empty
        };

        var count = 0;
        foreach (var cookie in cookies)
        {
            var domain = SanitizedField(cookie.Domain).Trim();
            var name = SanitizedField(cookie.Name).Trim();
            if (string.IsNullOrEmpty(domain) || string.IsNullOrEmpty(name))
                continue;

            var rawPath = SanitizedField(cookie.Path);
            var path = string.IsNullOrEmpty(rawPath) ? "/" : rawPath;
            var value = SanitizedField(cookie.Value);
            var includeSubdomains = domain.StartsWith('.') ? "TRUE" : "FALSE";
            var domainColumn = (cookie.HttpOnly == true && !domain.StartsWith("#HttpOnly_", StringComparison.Ordinal))
                ? $"#HttpOnly_{domain}"
                : domain;
            var secureFlag = cookie.Secure ? "TRUE" : "FALSE";
            var expiryEpoch = (cookie.ExpirationDate is double exp && double.IsFinite(exp) && exp > 0)
                ? ((long)exp).ToString()
                : "0";

            lines.Add(string.Join('\t', domainColumn, includeSubdomains, path, secureFlag, expiryEpoch, name, value));
            count++;
        }

        return (string.Join("\n", lines) + "\n", count);
    }

    public static int Write(IEnumerable<BrowserCookieItem> cookies, string filePath)
    {
        var (content, count) = Format(cookies);
        var dir = Path.GetDirectoryName(filePath);
        if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
        {
            Directory.CreateDirectory(dir);
        }
        File.WriteAllText(filePath, content, new UTF8Encoding(encoderShouldEmitUTF8Identifier: false));
        return count;
    }
}

public static class LocalBridgeOriginPolicy
{
    public static bool IsAllowedOrigin(string? rawOrigin)
    {
        if (string.IsNullOrWhiteSpace(rawOrigin))
            return true;

        if (!Uri.TryCreate(rawOrigin.Trim(), UriKind.Absolute, out var uri))
            return false;

        var scheme = uri.Scheme.ToLowerInvariant();
        if (scheme is "chrome-extension" or "moz-extension" or "safari-web-extension")
        {
            return !string.IsNullOrEmpty(uri.Host);
        }

        if (scheme == "http")
        {
            var host = uri.Host.ToLowerInvariant();
            return host == "127.0.0.1" || host == "localhost";
        }

        return false;
    }
}
