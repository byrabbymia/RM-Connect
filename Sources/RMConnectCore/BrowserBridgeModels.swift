import Foundation

/// A single cookie captured by the browser companion extension for yt-dlp handoff.
public struct BrowserCookieItem: Codable, Equatable, Sendable {
    public let domain: String
    public let path: String
    public let secure: Bool
    public let expirationDate: Double?
    public let name: String
    public let value: String
    public let httpOnly: Bool?

    public init(
        domain: String,
        path: String = "/",
        secure: Bool = true,
        expirationDate: Double? = nil,
        name: String,
        value: String,
        httpOnly: Bool? = false
    ) {
        self.domain = domain
        self.path = path
        self.secure = secure
        self.expirationDate = expirationDate
        self.name = name
        self.value = value
        self.httpOnly = httpOnly
    }
}

/// Action requested by the browser companion or rmconnect:// deep link.
public enum BrowserGrabAction: String, Codable, Equatable, Sendable {
    case download
    case preview
    case thumbnail
}

/// Payload sent by the browser extension or rmconnect:// deep link to grab media.
public struct BrowserGrabRequest: Codable, Equatable, Sendable {
    public let url: String
    public let preset: FormatPreset?
    public let autoStart: Bool?
    public let action: BrowserGrabAction?
    public let source: String?
    public let browserName: String?
    public let cookies: [BrowserCookieItem]?
    public let referer: String?
    public let userAgent: String?
    public let pageTitle: String?
    public let fallbackStreams: [String]?

    public var resolvedAction: BrowserGrabAction {
        if let action { return action }
        return (autoStart == false) ? .preview : .download
    }

    public init(
        url: String,
        preset: FormatPreset? = nil,
        autoStart: Bool? = true,
        action: BrowserGrabAction? = nil,
        source: String? = nil,
        browserName: String? = nil,
        cookies: [BrowserCookieItem]? = nil,
        referer: String? = nil,
        userAgent: String? = nil,
        pageTitle: String? = nil,
        fallbackStreams: [String]? = nil
    ) {
        self.url = url
        self.preset = preset
        self.autoStart = autoStart
        self.action = action
        self.source = source
        self.browserName = browserName
        self.cookies = cookies
        self.referer = referer
        self.userAgent = userAgent
        self.pageTitle = pageTitle
        self.fallbackStreams = fallbackStreams
    }
}

/// Download item queued when another grab arrives while a download is active.
public struct QueuedGrabRequest: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let url: String
    public let preset: FormatPreset
    public let sourceLabel: String
    public let extensionCookiesPath: String?
    public let extensionCookieCount: Int
    public let extensionBrowserName: String?
    public let referer: String?
    public let userAgent: String?
    public var pageTitle: String?
    public var thumbnailURL: String?
    public var platform: String
    public let fallbackStreams: [String]
    public var cachedMetadata: VideoMetadata?

    public init(
        id: UUID = UUID(),
        url: String,
        preset: FormatPreset,
        sourceLabel: String,
        extensionCookiesPath: String? = nil,
        extensionCookieCount: Int = 0,
        extensionBrowserName: String? = nil,
        referer: String? = nil,
        userAgent: String? = nil,
        pageTitle: String? = nil,
        thumbnailURL: String? = nil,
        platform: String? = nil,
        fallbackStreams: [String] = [],
        cachedMetadata: VideoMetadata? = nil
    ) {
        self.id = id
        self.url = url
        self.preset = preset
        self.sourceLabel = sourceLabel
        self.extensionCookiesPath = extensionCookiesPath
        self.extensionCookieCount = extensionCookieCount
        self.extensionBrowserName = extensionBrowserName
        self.referer = referer
        self.userAgent = userAgent
        self.pageTitle = pageTitle
        self.thumbnailURL = thumbnailURL ?? Self.quickThumbnailURL(for: url)
        self.platform = platform ?? Self.quickPlatformName(for: url)
        self.fallbackStreams = fallbackStreams
        self.cachedMetadata = cachedMetadata
    }

    public static func quickPlatformName(for rawURL: String) -> String {
        let lower = rawURL.lowercased()
        if lower.contains("youtube.com") || lower.contains("youtu.be") { return "YouTube" }
        if lower.contains("instagram.com") { return "Instagram" }
        if lower.contains("facebook.com") || lower.contains("fb.watch") { return "Facebook" }
        if lower.contains("linkedin.com") || lower.contains("lnkd.in") || lower.contains("licdn.com") { return "LinkedIn" }
        if lower.contains("tiktok.com") { return "TikTok" }
        if lower.contains("://x.com") || lower.contains(".x.com") || lower.contains("twitter.com") { return "X" }
        if lower.contains("threads.net") || lower.contains("threads.com") { return "Threads" }
        if lower.contains("reddit.com") { return "Reddit" }
        if lower.contains("vimeo.com") { return "Vimeo" }
        if lower.contains("twitch.tv") { return "Twitch" }
        return "Web"
    }

    public static func quickThumbnailURL(for rawURL: String) -> String? {
        guard let components = URLComponents(string: rawURL) else { return nil }
        let host = (components.host ?? "").lowercased()
        var videoID: String?
        if host.contains("youtu.be") {
            let candidate = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).split(separator: "/").first.map(String.init)
            if let candidate, candidate.count == 11 { videoID = candidate }
        } else if host.contains("youtube.com") {
            if let v = components.queryItems?.first(where: { $0.name == "v" })?.value, v.count == 11 {
                videoID = v
            } else {
                let parts = components.path.split(separator: "/").map(String.init)
                if parts.count >= 2 && (parts[0] == "shorts" || parts[0] == "embed" || parts[0] == "live"), parts[1].count == 11 {
                    videoID = parts[1]
                }
            }
        }
        guard let id = videoID else { return nil }
        return "https://i.ytimg.com/vi/\(id)/hqdefault.jpg"
    }
}

public struct BridgeQueueItemSummary: Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let preset: String
    public let platform: String
    public let thumbnailURL: String?

    public init(id: String, title: String, preset: String, platform: String, thumbnailURL: String? = nil) {
        self.id = id
        self.title = title
        self.preset = preset
        self.platform = platform
        self.thumbnailURL = thumbnailURL
    }
}

/// Health payload returned to the browser extension from GET /health.
public struct BridgeHealthResponse: Codable, Equatable, Sendable {
    public let ok: Bool
    public let app: String
    public let version: String
    public let port: Int
    public let stage: String
    public let percent: Double
    public let activeURL: String?
    public let activeTitle: String?
    public let activeThumbnailURL: String?
    public let speedText: String?
    public let etaText: String?
    public let queueCount: Int
    public let queueItems: [BridgeQueueItemSummary]?
    public let ytDlpAvailable: Bool
    public let ffmpegAvailable: Bool
    public let supportsExtensionCookies: Bool

    public init(
        ok: Bool,
        app: String = "RM Connect",
        version: String = "3.2.0",
        port: Int,
        stage: String,
        percent: Double,
        activeURL: String?,
        activeTitle: String? = nil,
        activeThumbnailURL: String? = nil,
        speedText: String? = nil,
        etaText: String? = nil,
        queueCount: Int,
        queueItems: [BridgeQueueItemSummary]? = nil,
        ytDlpAvailable: Bool,
        ffmpegAvailable: Bool,
        supportsExtensionCookies: Bool = true
    ) {
        self.ok = ok
        self.app = app
        self.version = version
        self.port = port
        self.stage = stage
        self.percent = percent
        self.activeURL = activeURL
        self.activeTitle = activeTitle
        self.activeThumbnailURL = activeThumbnailURL
        self.speedText = speedText
        self.etaText = etaText
        self.queueCount = queueCount
        self.queueItems = queueItems
        self.ytDlpAvailable = ytDlpAvailable
        self.ffmpegAvailable = ffmpegAvailable
        self.supportsExtensionCookies = supportsExtensionCookies
    }
}

/// Acknowledgement returned to the browser extension from POST /grab.
public struct BridgeGrabResponse: Codable, Equatable, Sendable {
    public let ok: Bool
    public let accepted: Bool
    public let queued: Bool
    public let queuePosition: Int
    public let url: String
    public let preset: String
    public let action: String
    public let cookiesSynced: Int
    public let message: String

    public init(
        ok: Bool,
        accepted: Bool,
        queued: Bool,
        queuePosition: Int,
        url: String,
        preset: String,
        action: String = "download",
        cookiesSynced: Int,
        message: String
    ) {
        self.ok = ok
        self.accepted = accepted
        self.queued = queued
        self.queuePosition = queuePosition
        self.url = url
        self.preset = preset
        self.action = action
        self.cookiesSynced = cookiesSynced
        self.message = message
    }
}

public struct BridgeQueueActionRequest: Codable, Equatable, Sendable {
    public let action: String
    public let id: String?

    public init(action: String, id: String? = nil) {
        self.action = action
        self.id = id
    }
}

public struct BridgeBatchGrabRequest: Codable, Equatable, Sendable {
    public let urls: [String]
    public let preset: FormatPreset?
    public let source: String?
    public let browserName: String?
    public let cookies: [BrowserCookieItem]?
    public let userAgent: String?

    public init(
        urls: [String],
        preset: FormatPreset? = nil,
        source: String? = nil,
        browserName: String? = nil,
        cookies: [BrowserCookieItem]? = nil,
        userAgent: String? = nil
    ) {
        self.urls = urls
        self.preset = preset
        self.source = source
        self.browserName = browserName
        self.cookies = cookies
        self.userAgent = userAgent
    }
}

public struct BridgeBatchGrabResponse: Codable, Equatable, Sendable {
    public let ok: Bool
    public let addedCount: Int
    public let queueCount: Int
    public let message: String

    public init(ok: Bool, addedCount: Int, queueCount: Int, message: String) {
        self.ok = ok
        self.addedCount = addedCount
        self.queueCount = queueCount
        self.message = message
    }
}

/// Parses and builds custom rmconnect:// (plus legacy izzvideo:// & editsgrab://) deep-link URLs.
public enum RMDeepLink {
    public static let scheme = "rmconnect"
    public static let supportedSchemes: Set<String> = ["rmconnect", "izzvideo", "editsgrab"]

    public static func parse(_ deepLinkURL: URL) -> BrowserGrabRequest? {
        guard let components = URLComponents(url: deepLinkURL, resolvingAgainstBaseURL: false),
              let scheme = components.scheme?.lowercased(),
              supportedSchemes.contains(scheme) else {
            return nil
        }

        let host = components.host?.lowercased() ?? ""
        let path = components.path.lowercased()
        let isGrabRoute = host.isEmpty || host == "grab" || path == "/grab" || path.isEmpty
        guard isGrabRoute else { return nil }

        let items = components.queryItems ?? []
        func query(_ name: String) -> String? {
            items.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })?.value
        }

        guard let rawTarget = query("url") ?? query("u") else { return nil }
        let normalizedTarget = YTDLPParser.normalizedURLString(rawTarget)
        guard YTDLPParser.isValidSupportedURL(normalizedTarget) else { return nil }

        let preset = parsePreset(query("preset") ?? query("format"))
        let autoStart = parseBool(query("autostart") ?? query("auto"), defaultValue: true)
        let action = query("action").flatMap { BrowserGrabAction(rawValue: $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) }
        let source = query("source") ?? "url-scheme"
        let browserName = query("browser")
        let referer = query("referer") ?? query("ref")
        let pageTitle = query("title")

        return BrowserGrabRequest(
            url: normalizedTarget,
            preset: preset,
            autoStart: autoStart,
            action: action,
            source: source,
            browserName: browserName,
            cookies: nil,
            referer: referer,
            userAgent: nil,
            pageTitle: pageTitle,
            fallbackStreams: nil
        )
    }

    public static func parsePreset(_ raw: String?) -> FormatPreset? {
        guard let token = raw?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
              !token.isEmpty else {
            return nil
        }

        switch token {
        case "bestmp4", "best_mp4", "mp4", "premiere":
            return .bestMP4
        case "hd1080", "1080p", "1080", "fhd":
            return .hd1080
        case "maxquality", "max_quality", "4k", "best", "max":
            return .maxQuality
        case "proresmov", "prores", "mov":
            return .proResMOV
        case "audiowav", "audio_wav", "wav":
            return .audioWAV
        case "audioflac", "flac":
            return .audioFLAC
        case "audiomp3", "audio_mp3", "mp3":
            return .audioMP3
        case "audiom4a", "m4a", "aac":
            return .audioM4A
        default:
            return nil
        }
    }

    public static func makeURL(
        url targetURL: String,
        preset: FormatPreset? = nil,
        autoStart: Bool = true,
        source: String? = nil
    ) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "grab"
        var queryItems = [URLQueryItem(name: "url", value: targetURL)]
        if let preset {
            queryItems.append(URLQueryItem(name: "preset", value: preset.rawValue))
        }
        queryItems.append(URLQueryItem(name: "autostart", value: autoStart ? "1" : "0"))
        if let source, !source.isEmpty {
            queryItems.append(URLQueryItem(name: "source", value: source))
        }
        components.queryItems = queryItems
        return components.url
    }

    private static func parseBool(_ raw: String?, defaultValue: Bool) -> Bool {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !value.isEmpty else {
            return defaultValue
        }
        switch value {
        case "0", "false", "no", "off":
            return false
        case "1", "true", "yes", "on":
            return true
        default:
            return defaultValue
        }
    }
}

public typealias IZZDeepLink = RMDeepLink
public typealias EditsGrabDeepLink = RMDeepLink

/// Serializes browser extension cookies into sanitized Netscape cookies.txt format.
public enum NetscapeCookieWriter {
    public static func sanitizedField(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\t", with: "")
            .replacingOccurrences(of: "\0", with: "")
    }

    public static func format(cookies: [BrowserCookieItem]) -> (content: String, count: Int) {
        var lines: [String] = [
            "# Netscape HTTP Cookie File",
            "# Generated locally by RM Connect Browser Integration (@byrabbymia)",
            ""
        ]

        var count = 0
        for cookie in cookies {
            let domain = sanitizedField(cookie.domain).trimmingCharacters(in: .whitespacesAndNewlines)
            let name = sanitizedField(cookie.name).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !domain.isEmpty, !name.isEmpty else { continue }

            let rawPath = sanitizedField(cookie.path)
            let path = rawPath.isEmpty ? "/" : rawPath
            let value = sanitizedField(cookie.value)
            let includeSubdomains = domain.hasPrefix(".") ? "TRUE" : "FALSE"
            let domainColumn = (cookie.httpOnly == true && !domain.hasPrefix("#HttpOnly_"))
                ? "#HttpOnly_\(domain)"
                : domain
            let secureFlag = cookie.secure ? "TRUE" : "FALSE"
            let expiryEpoch: Int
            if let exp = cookie.expirationDate, exp.isFinite, exp > 0 {
                expiryEpoch = Int(exp)
            } else {
                expiryEpoch = 0
            }

            lines.append([
                domainColumn,
                includeSubdomains,
                path,
                secureFlag,
                String(expiryEpoch),
                name,
                value
            ].joined(separator: "\t"))
            count += 1
        }

        return (lines.joined(separator: "\n") + "\n", count)
    }

    @discardableResult
    public static func write(cookies: [BrowserCookieItem], toFileURL fileURL: URL) throws -> Int {
        let formatted = format(cookies: cookies)
        let fm = FileManager.default
        let dirURL = fileURL.deletingLastPathComponent()
        if !fm.fileExists(atPath: dirURL.path) {
            try fm.createDirectory(at: dirURL, withIntermediateDirectories: true)
        }
        try formatted.content.write(to: fileURL, atomically: true, encoding: .utf8)
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        return formatted.count
    }
}

/// Restricts localhost bridge access strictly to browser extensions and direct loopback callers.
public enum LocalBridgeOriginPolicy {
    public static func isAllowedOrigin(_ rawOrigin: String?) -> Bool {
        guard let trimmed = rawOrigin?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return true
        }
        guard let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased() else {
            return false
        }

        if scheme == "chrome-extension" || scheme == "moz-extension" || scheme == "safari-web-extension" {
            return !(components.host?.isEmpty ?? true)
        }

        if scheme == "http", let host = components.host?.lowercased() {
            return host == "127.0.0.1" || host == "localhost"
        }

        return false
    }
}
