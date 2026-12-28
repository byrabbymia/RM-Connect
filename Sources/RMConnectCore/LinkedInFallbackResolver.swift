import Foundation

public struct LinkedInResolvedMedia: Sendable, Equatable {
    public let id: String
    public let title: String
    public let uploader: String?
    public let thumbnailURL: URL?
    public let bestStreamURL: String
    public let allStreamURLs: [String]
    public let webpageURL: String
}

/// Resolves direct `dms.licdn.com` video streams from LinkedIn posts/feeds when `yt-dlp`'s
/// built-in LinkedIn extractor hits logged-in SSR shell markup or guest auth walls.
public enum LinkedInFallbackResolver {
    public static func isLinkedInURL(_ rawURL: String) -> Bool {
        guard let host = URLComponents(string: rawURL.trimmingCharacters(in: .whitespacesAndNewlines))?.host?.lowercased() else {
            return false
        }
        return host == "linkedin.com"
            || host.hasSuffix(".linkedin.com")
            || host == "lnkd.in"
            || host.hasSuffix(".lnkd.in")
    }

    public static func isLinkedInCDNStream(_ rawURL: String) -> Bool {
        let lower = rawURL.lowercased()
        return lower.contains("licdn.com/dms/playback")
            || lower.contains("dms.licdn.com/playlist/vid")
            || (lower.contains("licdn.com/") && (lower.contains("/mp4-") || lower.contains(".m3u8")))
    }

    public static func resolve(
        urlString: String,
        cookiesFilePath: String? = nil,
        referer: String? = nil,
        userAgent: String? = nil
    ) async -> LinkedInResolvedMedia? {
        let cleanedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isLinkedInURL(cleanedURL), let targetURL = URL(string: cleanedURL) else {
            return nil
        }

        let ua = (userAgent?.isEmpty == false)
            ? userAgent!
            : "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

        let cookieHeader = cookieHeaderForLinkedIn(fromNetscapeFile: cookiesFilePath)

        // Try authenticated HTML first if cookies exist (gets React/Ember JSON streams & private feed posts),
        // then fall back to clean anonymous request (gets public SSR `<video data-sources>`).
        let attemptHeaders: [String?] = cookieHeader != nil ? [cookieHeader, nil] : [nil]
        for header in attemptHeaders {
            if let resolved = await fetchAndParse(
                url: targetURL,
                cookieHeader: header,
                referer: referer,
                userAgent: ua
            ) {
                return resolved
            }
        }
        return nil
    }

    private static func fetchAndParse(
        url: URL,
        cookieHeader: String?,
        referer: String?,
        userAgent: String
    ) async -> LinkedInResolvedMedia? {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        req.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        if let referer, !referer.isEmpty {
            req.setValue(referer, forHTTPHeaderField: "Referer")
        }
        if let cookieHeader, !cookieHeader.isEmpty {
            req.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        }

        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let html = String(data: data, encoding: .utf8),
              !html.isEmpty else {
            return nil
        }

        let resolvedURL = response.url?.absoluteString ?? url.absoluteString
        return parseFromHTML(html, sourceURL: resolvedURL)
    }

    public static func parseFromHTML(_ html: String, sourceURL: String) -> LinkedInResolvedMedia? {
        let streams = extractRankedStreams(from: html)
        guard let bestStream = streams.first else {
            return nil
        }

        let rawTitle = firstRegexMatch(
            in: html,
            pattern: #"<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']"#
        ) ?? firstRegexMatch(
            in: html,
            pattern: #"<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:title["']"#
        ) ?? firstRegexMatch(
            in: html,
            pattern: #"<title>([^<]+)</title>"#
        )

        let title = cleanHTMLText(rawTitle)
            .replacingOccurrences(of: " | LinkedIn", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let rawThumb = firstRegexMatch(
            in: html,
            pattern: #"<meta[^>]+property=["']og:image["'][^>]+content=["']([^"']+)["']"#
        ) ?? firstRegexMatch(
            in: html,
            pattern: #"<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:image["']"#
        ) ?? firstRegexMatch(
            in: html,
            pattern: #"data-poster-url=["']([^"']+)["']"#
        )

        let thumbURL = rawThumb
            .map(unescapeURLString)
            .flatMap { URL(string: $0) }

        let author = firstRegexMatch(
            in: html,
            pattern: #""author"\s*:\s*\{[^}]*"name"\s*:\s*"([^"]+)""#
        ).map(cleanHTMLText)

        let videoID = firstRegexMatch(in: sourceURL, pattern: #"(?:activity|ugcPost|share)[:\-](\d{10,})"#)
            ?? "linkedin-\(abs(bestStream.hashValue))"

        return LinkedInResolvedMedia(
            id: videoID,
            title: title.isEmpty ? "LinkedIn Video" : title,
            uploader: author,
            thumbnailURL: thumbURL,
            bestStreamURL: bestStream,
            allStreamURLs: streams,
            webpageURL: sourceURL
        )
    }

    public static func extractRankedStreams(from html: String) -> [String] {
        // Normalize HTML entities and JSON escapes so all dms.licdn.com URLs scan cleanly
        let normalized = html
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "\\u0026", with: "&")
            .replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "&quot;", with: "\"")

        var candidates: [(url: String, score: Int)] = []
        var seen = Set<String>()

        func consider(_ raw: String, explicitBitrate: Int = 0) {
            let trimmed = raw
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'\\,;"))
            guard trimmed.hasPrefix("https://"),
                  isPlayableLinkedInStreamCandidate(trimmed),
                  seen.insert(trimmed).inserted else {
                return
            }
            candidates.append((trimmed, scoreStreamURL(trimmed, explicitBitrate: explicitBitrate)))
        }

        // 1) Extract structured JSON `data-sources` if present
        if let regex = try? NSRegularExpression(pattern: #"data-sources\s*=\s*["'](\[.*?\])["']"#) {
            let ns = html as NSString
            let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
            for m in matches where m.numberOfRanges > 1 {
                let rawJSON = ns.substring(with: m.range(at: 1))
                    .replacingOccurrences(of: "&quot;", with: "\"")
                    .replacingOccurrences(of: "&amp;", with: "&")
                if let jsonData = rawJSON.data(using: .utf8),
                   let arr = try? JSONSerialization.jsonObject(with: jsonData) as? [[String: Any]] {
                    for entry in arr {
                        if let src = entry["src"] as? String {
                            let bitrate = (entry["data-bitrate"] as? Int)
                                ?? (entry["bitrate"] as? Int)
                                ?? 0
                            consider(src, explicitBitrate: bitrate)
                        }
                    }
                }
            }
        }

        // 2) Scan all dms.licdn.com / media.licdn.com playback URLs across HTML & inline bpr-guid JSON
        if let urlRegex = try? NSRegularExpression(
            pattern: #"https://[A-Za-z0-9.\-]*licdn\.com/(?:dms/(?:playback/)?vid|playlist/vid)[^\s"'<>\\]+"#
        ) {
            let ns = normalized as NSString
            let matches = urlRegex.matches(in: normalized, range: NSRange(location: 0, length: ns.length))
            for m in matches {
                consider(ns.substring(with: m.range))
            }
        }

        return candidates
            .sorted { $0.score > $1.score }
            .map(\.url)
    }

    private static func isPlayableLinkedInStreamCandidate(_ url: String) -> Bool {
        let lower = url.lowercased()
        if lower.contains("/dms/image/") || lower.contains("thumbnail") || lower.contains(".jpg") || lower.contains(".png") || lower.contains(".webp") || lower.contains(".vtt") {
            return false
        }
        return lower.contains("/playlist/vid/")
            || lower.contains("/dms/playback/")
            || lower.contains(".mp4")
            || lower.contains(".m3u8")
    }

    private static func scoreStreamURL(_ url: String, explicitBitrate: Int) -> Int {
        let lower = url.lowercased()
        var score = explicitBitrate > 0 ? min(explicitBitrate / 1000, 10000) : 0
        if lower.contains("mp4-1080p") || lower.contains("1080p") { score += 50000 }
        else if lower.contains("mp4-720p") || lower.contains("720p") { score += 40000 }
        else if lower.contains("mp4-540p") || lower.contains("540p") { score += 30000 }
        else if lower.contains("hls") || lower.contains(".m3u8") { score += 35000 }
        else if lower.contains("mp4-480p") || lower.contains("480p") { score += 20000 }
        else if lower.contains("mp4-360p") || lower.contains("360p") { score += 10000 }
        if lower.contains("/mp4-") { score += 1500 }
        if lower.contains("ambisonics") || lower.contains("audio") { score -= 5000 }
        return score
    }

    public static func syntheticMetadata(from resolved: LinkedInResolvedMedia) -> VideoMetadata {
        let has1080 = resolved.allStreamURLs.contains { $0.localizedCaseInsensitiveContains("1080p") }
        let has720 = resolved.allStreamURLs.contains { $0.localizedCaseInsensitiveContains("720p") }
        let resLabel = has1080 ? "1080p HD" : (has720 ? "720p HD" : "HD")
        let maxH = has1080 ? 1080 : (has720 ? 720 : 720)
        return VideoMetadata(
            id: resolved.id,
            title: resolved.title,
            durationSeconds: nil,
            durationDisplay: "VIDEO",
            thumbnailURL: resolved.thumbnailURL,
            uploader: resolved.uploader,
            platform: "LinkedIn",
            resolutionLabel: resLabel,
            maxHeight: maxH,
            fps: nil,
            videoCodec: "H.264",
            audioCodec: "AAC",
            estimatedFilesizeText: nil,
            uploadDateDisplay: nil,
            chapterCount: 0,
            subtitleLanguages: [],
            availableResolutions: has1080 ? ["1080p", "720p"] : ["720p"],
            webpageURL: resolved.webpageURL,
            isLive: false
        )
    }

    private static func cookieHeaderForLinkedIn(fromNetscapeFile path: String?) -> String? {
        guard let path, !path.isEmpty,
              let content = try? String(contentsOfFile: path, encoding: .utf8) else {
            return nil
        }
        var pairs: [String] = []
        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            let cleanLine: String
            if line.hasPrefix("#HttpOnly_") {
                cleanLine = String(line.dropFirst("#HttpOnly_".count))
            } else if line.hasPrefix("#") {
                continue
            } else {
                cleanLine = line
            }
            let cols = cleanLine.components(separatedBy: "\t")
            guard cols.count >= 7 else { continue }
            let domain = cols[0].lowercased()
            if domain.contains("linkedin.com") || domain.contains("licdn.com") {
                pairs.append("\(cols[5])=\(cols[6])")
            }
        }
        return pairs.isEmpty ? nil : pairs.joined(separator: "; ")
    }

    private static func unescapeURLString(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "\\u0026", with: "&")
            .replacingOccurrences(of: "\\/", with: "/")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func cleanHTMLText(_ raw: String?) -> String {
        guard let raw else { return "" }
        return raw
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func firstRegexMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges > 1 else {
            return nil
        }
        return ns.substring(with: match.range(at: 1))
    }
}
