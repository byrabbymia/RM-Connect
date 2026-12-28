import Foundation
import Testing
@testable import RMConnectCore

@Suite("RM Connect Browser Bridge, Deep Link & Silent Menu Bar Tests")
struct BrowserBridgeTests {
    @Test("Parses rmconnect:// and legacy izzvideo:// / editsgrab:// deep links across presets cleanly")
    func deepLinkParsing() throws {
        let url1 = try #require(
            URL(string: "rmconnect://grab?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw&preset=1080p&autostart=1&source=bookmarklet")
        )
        let req1 = try #require(RMDeepLink.parse(url1))
        #expect(req1.url == "https://www.youtube.com/watch?v=jNQXAC9IVRw")
        #expect(req1.preset == .hd1080)
        #expect(req1.autoStart == true)

        let url2 = try #require(
            URL(string: "editsgrab://grab?u=https%3A%2F%2Fwww.instagram.com%2Freel%2Fabc%2F&format=prores&autostart=0")
        )
        let req2 = try #require(RMDeepLink.parse(url2))
        #expect(req2.preset == .proResMOV)
        #expect(req2.autoStart == false)

        let thumbURL = try #require(
            URL(string: "rmconnect://grab?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw&action=thumbnail&source=bookmarklet")
        )
        let thumbReq = try #require(RMDeepLink.parse(thumbURL))
        #expect(thumbReq.action == .thumbnail)

        let badURL = try #require(URL(string: "rmconnect://grab?url=file:///etc/passwd"))
        #expect(RMDeepLink.parse(badURL) == nil)
    }

    @Test("Sanitizes and formats Netscape cookies with 0600 permissions")
    func netscapeCookieFormattingAndWrite() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("RMConnectCookieTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let targetFile = tempDir.appendingPathComponent("cookies.txt")
        let count = try NetscapeCookieWriter.write(
            cookies: [
                BrowserCookieItem(
                    domain: ".instagram.com\r\n",
                    path: "/\t",
                    secure: true,
                    expirationDate: 1900000000,
                    name: "sessionid",
                    value: "abc123\ninjected",
                    httpOnly: true
                )
            ],
            toFileURL: targetFile
        )

        #expect(count == 1)
        let written = try String(contentsOf: targetFile, encoding: .utf8)
        #expect(written.contains("#HttpOnly_.instagram.com\tTRUE\t/\tTRUE\t1900000000\tsessionid\tabc123injected"))
        let attrs = try FileManager.default.attributesOfItem(atPath: targetFile.path)
        #expect((attrs[.posixPermissions] as? NSNumber)?.intValue == 0o600)
    }

    @Test("Enforces loopback/extension Origin policy strictly")
    func originValidation() {
        #expect(LocalBridgeOriginPolicy.isAllowedOrigin(nil))
        #expect(LocalBridgeOriginPolicy.isAllowedOrigin("chrome-extension://abcdefghijklmnop"))
        #expect(LocalBridgeOriginPolicy.isAllowedOrigin("http://127.0.0.1:47921"))
        #expect(!LocalBridgeOriginPolicy.isAllowedOrigin("https://evil.example.com"))
    }

    @Test("Serves live HTTP GET /health (RM Connect 3.0.0) and POST /grab")
    func liveLocalBridgeServerHTTP() async throws {
        let recorder = GrabRecorder()
        let server = LocalBridgeServer(
            port: 0,
            healthProvider: {
                BridgeHealthResponse(
                    ok: true,
                    port: 47921,
                    stage: "idle",
                    percent: 0,
                    activeURL: nil,
                    queueCount: 0,
                    ytDlpAvailable: true,
                    ffmpegAvailable: true
                )
            },
            grabHandler: { request in
                await recorder.record(request)
                return BridgeGrabResponse(
                    ok: true,
                    accepted: true,
                    queued: false,
                    queuePosition: 0,
                    url: request.url,
                    preset: (request.preset ?? .bestMP4).rawValue,
                    action: request.resolvedAction.rawValue,
                    cookiesSynced: request.cookies?.count ?? 0,
                    message: "Accepted"
                )
            }
        )

        let port = try await server.start()
        defer { server.stop() }
        #expect(port > 0)

        let healthURL = try #require(URL(string: "http://127.0.0.1:\(port)/health"))
        let (healthData, healthResp) = try await URLSession.shared.data(from: healthURL)
        #expect((healthResp as? HTTPURLResponse)?.statusCode == 200)
        let decodedHealth = try JSONDecoder().decode(BridgeHealthResponse.self, from: healthData)
        #expect(decodedHealth.ok)
        #expect(decodedHealth.app == "RM Connect")
        #expect(decodedHealth.version == "3.2.0")

        let grabURL = try #require(URL(string: "http://127.0.0.1:\(port)/grab"))
        var extReq = URLRequest(url: grabURL)
        extReq.httpMethod = "POST"
        extReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        extReq.setValue("chrome-extension://fakeextensionid123", forHTTPHeaderField: "Origin")
        extReq.httpBody = try JSONEncoder().encode(
            BrowserGrabRequest(
                url: "https://www.instagram.com/reel/DfsQcfKxO98/",
                preset: .audioWAV,
                autoStart: true,
                source: "connect-video-bar",
                browserName: "Chrome Extension",
                cookies: [BrowserCookieItem(domain: ".instagram.com", name: "ds_user_id", value: "999")]
            )
        )

        let (grabData, grabResp) = try await URLSession.shared.data(for: extReq)
        #expect((grabResp as? HTTPURLResponse)?.statusCode == 200)
        let decodedGrab = try JSONDecoder().decode(BridgeGrabResponse.self, from: grabData)
        #expect(decodedGrab.ok)
        #expect(decodedGrab.action == "download")
        #expect(decodedGrab.preset == "audioWAV")
        #expect(decodedGrab.cookiesSynced == 1)

        var thumbReq = URLRequest(url: grabURL)
        thumbReq.httpMethod = "POST"
        thumbReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        thumbReq.setValue("chrome-extension://fakeextensionid123", forHTTPHeaderField: "Origin")
        thumbReq.httpBody = try JSONEncoder().encode(
            BrowserGrabRequest(
                url: "https://www.youtube.com/watch?v=jNQXAC9IVRw",
                preset: .maxQuality,
                autoStart: true,
                action: .thumbnail,
                source: "connect-video-popover",
                browserName: "Chrome Extension"
            )
        )
        let (thumbData, thumbResp) = try await URLSession.shared.data(for: thumbReq)
        #expect((thumbResp as? HTTPURLResponse)?.statusCode == 200)
        let decodedThumb = try JSONDecoder().decode(BridgeGrabResponse.self, from: thumbData)
        #expect(decodedThumb.ok)
        #expect(decodedThumb.action == "thumbnail")

        var evilReq = URLRequest(url: grabURL)
        evilReq.httpMethod = "POST"
        evilReq.setValue("https://malicious-site.example", forHTTPHeaderField: "Origin")
        evilReq.httpBody = Data("{\"url\":\"https://youtube.com/watch?v=123\"}".utf8)
        let (_, evilResp) = try await URLSession.shared.data(for: evilReq)
        #expect((evilResp as? HTTPURLResponse)?.statusCode == 403)
    }

    @Test("YTDLPService handles Connect Video requests silently by default without activating window")
    @MainActor
    func serviceSilentMenuBarExtensionGrab() {
        let suiteName = "RMConnectTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = YTDLPService(
            toolPaths: ToolPaths(ytDlpPath: "/nonexistent/yt-dlp", ffmpegPath: "/nonexistent/ffmpeg"),
            defaults: defaults,
            startBrowserBridge: false
        )

        var windowActivatedCount = 0
        service.onActivateWindowRequest = { windowActivatedCount += 1 }
        #expect(service.autoBringToFrontOnGrab == false)

        let response = service.handleIncomingBrowserGrab(
            BrowserGrabRequest(
                url: "https://x.com/byrabbymia/status/123456",
                preset: .hd1080,
                autoStart: false,
                source: "toolbar-popup",
                browserName: "Chrome Extension",
                cookies: [BrowserCookieItem(domain: ".x.com", name: "auth_token", value: "tok123")]
            )
        )

        #expect(response.ok)
        #expect(response.accepted)
        #expect(response.action == "preview")
        #expect(windowActivatedCount == 0)
        #expect(service.urlInput == "https://x.com/byrabbymia/status/123456")
        #expect(service.selectedPreset == .hd1080)
        #expect(YTDLPService.creatorInstagramURL.absoluteString == "https://www.instagram.com/byrabbymia/")

        let thumbResponse = service.handleIncomingBrowserGrab(
            BrowserGrabRequest(
                url: "https://x.com/byrabbymia/status/123456",
                preset: .hd1080,
                autoStart: true,
                action: .thumbnail,
                source: "connect-video-popover",
                browserName: "Chrome Extension"
            )
        )
        #expect(thumbResponse.ok)
        #expect(thumbResponse.action == "thumbnail")
        #expect(windowActivatedCount == 0)

        if let cookiePath = service.extensionCookiesPath {
            try? FileManager.default.removeItem(atPath: cookiePath)
        }
    }

    @Test("v3.1 defaults include fast 8-fragment speed, background auto-start, sequential queue, and follow unlock")
    @MainActor
    func v31QueueAndCreatorUnlock() {
        let suiteName = "RMConnectTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = YTDLPService(
            toolPaths: ToolPaths(ytDlpPath: "/nonexistent/yt-dlp", ffmpegPath: "/nonexistent/ffmpeg"),
            defaults: defaults,
            startBrowserBridge: false
        )

        #expect(service.launchAtLogin == true)
        #expect(service.customization.concurrentFragments == 8)
        #expect(service.hasUnlockedCreatorGate == false)
        #expect(service.currentBridgeHealth().version == "3.2.0")

        service.completeCreatorUnlock()
        #expect(service.hasUnlockedCreatorGate == true)
        #expect(service.isWelcomeGatePresented == false)

        let ytThumb = QueuedGrabRequest.quickThumbnailURL(for: "https://youtu.be/dQw4w9WgXcQ")
        #expect(ytThumb == "https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg")
        #expect(QueuedGrabRequest.quickPlatformName(for: "https://www.instagram.com/reel/abc/") == "Instagram")
        #expect(QueuedGrabRequest.quickPlatformName(for: "https://www.linkedin.com/feed/update/urn:li:activity:7151241570371948544/") == "LinkedIn")

        let item1 = QueuedGrabRequest(
            url: "https://www.youtube.com/watch?v=jNQXAC9IVRw",
            preset: .hd1080,
            sourceLabel: "Extension",
            thumbnailURL: QueuedGrabRequest.quickThumbnailURL(for: "https://www.youtube.com/watch?v=jNQXAC9IVRw"),
            platform: QueuedGrabRequest.quickPlatformName(for: "https://www.youtube.com/watch?v=jNQXAC9IVRw")
        )
        let item2 = QueuedGrabRequest(
            url: "https://www.instagram.com/reel/abc/",
            preset: .bestMP4,
            sourceLabel: "RM Connect",
            pageTitle: "Second Reel",
            platform: "Instagram"
        )
        service.enqueuePreparedItem(item1)
        service.enqueuePreparedItem(item2)
        #expect(service.downloadQueue.count == 2)
        _ = service.handleQueueBridgeAction(BridgeQueueActionRequest(action: "moveUp", id: item2.id.uuidString))
        #expect(service.downloadQueue.first?.id == item2.id)
        #expect(service.currentBridgeHealth().queueItems?.count == 2)
        #expect(service.currentBridgeHealth().queueItems?.last?.thumbnailURL == "https://i.ytimg.com/vi/jNQXAC9IVRw/hqdefault.jpg")

        let batchResp = service.handleBatchBridgeGrab(BridgeBatchGrabRequest(
            urls: [
                "https://www.linkedin.com/posts/demo-activity-7151241570371948544-abcd",
                "https://youtu.be/dQw4w9WgXcQ"
            ],
            preset: .hd1080
        ))
        #expect(batchResp.ok)
        #expect(batchResp.addedCount == 2)
        #expect(service.downloadQueue.count >= 3)
    }

    @Test("LinkedInFallbackResolver extracts 1080p/720p licdn.com streams from data-sources & bpr-guid HTML")
    func linkedInResolverExtraction() {
        #expect(LinkedInFallbackResolver.isLinkedInURL("https://www.linkedin.com/feed/update/urn:li:activity:7151241570371948544/"))
        #expect(LinkedInFallbackResolver.isLinkedInURL("https://lnkd.in/eXYZ123"))
        #expect(!LinkedInFallbackResolver.isLinkedInURL("https://www.youtube.com/watch?v=123"))

        let sampleHTML = """
        <html><head>
        <meta property="og:title" content="How We Shipped v3.2 | LinkedIn" />
        <meta property="og:image" content="https://media.licdn.com/dms/image/v2/sample/thumb.jpg?t=1&amp;e=2" />
        </head><body>
        <video data-sources="[{&quot;src&quot;:&quot;https://dms.licdn.com/playlist/vid/v2/abc/mp4-480p-30fp-crf28/0/170000?e=1&amp;t=a&quot;,&quot;type&quot;:&quot;video/mp4&quot;,&quot;data-bitrate&quot;:800000},{&quot;src&quot;:&quot;https://dms.licdn.com/playlist/vid/v2/abc/mp4-1080p-30fp-crf28/0/170000?e=1&amp;t=b&quot;,&quot;type&quot;:&quot;video/mp4&quot;,&quot;data-bitrate&quot;:4500000}]"></video>
        <code id="bpr-guid-1">{"progressiveStreams":[{"url":"https:\\/\\/dms.licdn.com\\/playlist\\/vid\\/v2\\/abc\\/mp4-720p-30fp-crf28\\/0\\/170000?e=1\\u0026t=c"}]}</code>
        </body></html>
        """

        let resolved = LinkedInFallbackResolver.parseFromHTML(
            sampleHTML,
            sourceURL: "https://www.linkedin.com/feed/update/urn:li:activity:7151241570371948544/"
        )
        #expect(resolved != nil)
        #expect(resolved?.title == "How We Shipped v3.2")
        #expect(resolved?.bestStreamURL.contains("mp4-1080p") == true)
        #expect(resolved?.allStreamURLs.count == 3)
        #expect(resolved?.thumbnailURL?.absoluteString.contains("media.licdn.com") == true)
        #expect(YTDLPParser.isDirectStreamOrOpaqueMediaURL(resolved?.bestStreamURL ?? "") == true)
        #expect(YTDLPParser.normalizePlatformName("LinkedIn") == "LinkedIn")
    }
}

private actor GrabRecorder {
    private(set) var items: [BrowserGrabRequest] = []

    func record(_ item: BrowserGrabRequest) {
        items.append(item)
    }
}
