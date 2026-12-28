import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
public final class YTDLPService: ObservableObject {
    public static let creatorInstagramURL = URL(string: "https://www.instagram.com/byrabbymia/")!

    @Published public var urlInput: String = ""
    @Published public var selectedPreset: FormatPreset {
        didSet {
            defaults.set(selectedPreset.rawValue, forKey: DefaultsKey.preset)
        }
    }
    @Published public var themeMode: AppThemeMode {
        didSet {
            defaults.set(themeMode.rawValue, forKey: DefaultsKey.themeMode)
        }
    }
    @Published public var appRunMode: AppRunMode {
        didSet {
            defaults.set(appRunMode.rawValue, forKey: DefaultsKey.appRunMode)
            onRunModeChanged?(appRunMode)
        }
    }
    @Published public var cookieBrowser: CookieBrowser {
        didSet {
            defaults.set(cookieBrowser.rawValue, forKey: DefaultsKey.cookieBrowser)
            failedLocalCookieBrowsers.removeValue(forKey: cookieBrowser)
            if !isApplyingExtensionState {
                extensionCookiesPath = nil
                extensionCookiesSummary = nil
            }
            cookieFallbackNotice = nil
            lastFetchedKey = nil
        }
    }
    @Published public var cookiesFilePath: String {
        didSet {
            defaults.set(cookiesFilePath, forKey: DefaultsKey.cookiesFilePath)
            if !isApplyingExtensionState {
                extensionCookiesPath = nil
                extensionCookiesSummary = nil
            }
            lastFetchedKey = nil
        }
    }
    @Published public var folderRouting: FolderRoutingConfig {
        didSet {
            persistFolderRouting()
            defaults.set(folderRouting.defaultFolder, forKey: DefaultsKey.outputFolder)
        }
    }
    @Published public var customization: DownloadCustomization {
        didSet {
            persistCustomization()
        }
    }
    @Published public var keepRunningInMenuBar: Bool {
        didSet {
            defaults.set(keepRunningInMenuBar, forKey: DefaultsKey.keepRunningInMenuBar)
        }
    }
    @Published public var autoBringToFrontOnGrab: Bool {
        didSet {
            defaults.set(autoBringToFrontOnGrab, forKey: DefaultsKey.autoBringToFrontOnGrab)
        }
    }
    @Published public var autoMonitorClipboard: Bool {
        didSet {
            defaults.set(autoMonitorClipboard, forKey: DefaultsKey.autoMonitorClipboard)
            updateClipboardMonitorState()
        }
    }
    @Published public var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: DefaultsKey.launchAtLogin)
            if manageLoginItem {
                AppLoginItemManager.sync(enabled: launchAtLogin)
            }
        }
    }
    @Published public var duplicateGuardEnabled: Bool {
        didSet {
            defaults.set(duplicateGuardEnabled, forKey: DefaultsKey.duplicateGuardEnabled)
        }
    }
    @Published public var playSoundOnFinish: Bool {
        didSet {
            defaults.set(playSoundOnFinish, forKey: DefaultsKey.playSoundOnFinish)
        }
    }
    @Published public var hasUnlockedCreatorGate: Bool {
        didSet {
            defaults.set(hasUnlockedCreatorGate, forKey: DefaultsKey.hasUnlockedCreatorGate)
        }
    }
    @Published public var isWelcomeGatePresented: Bool = false

    @Published public private(set) var metadata: VideoMetadata?
    @Published public private(set) var thumbnailImage: NSImage?
    @Published public private(set) var isFetchingInfo: Bool = false
    @Published public private(set) var fetchErrorMessage: String?
    @Published public private(set) var cookieFallbackNotice: String?
    @Published public private(set) var extensionCookiesPath: String?
    @Published public private(set) var extensionCookiesSummary: String?

    @Published public private(set) var isDownloadingThumbnail: Bool = false
    @Published public private(set) var lastSavedThumbnailPath: String?
    @Published public private(set) var thumbnailStatusMessage: String?

    @Published public private(set) var stage: DownloadStage = .idle
    @Published public private(set) var progress: DownloadProgress = DownloadProgress()
    @Published public private(set) var logs: [LogEntry] = []
    @Published public var isLogDrawerOpen: Bool = false
    @Published public private(set) var downloadHistory: [DownloadHistoryItem] = []

    @Published public private(set) var downloadQueue: [QueuedGrabRequest] = []
    @Published public private(set) var queueThumbnails: [UUID: NSImage] = [:]
    @Published public private(set) var isBridgeListening: Bool = false
    @Published public private(set) var bridgePort: UInt16 = LocalBridgeServer.defaultPort
    @Published public private(set) var bridgeErrorMessage: String?
    @Published public private(set) var bridgeRequestsCount: Int = 0
    @Published public private(set) var ytDlpVersionText: String?
    @Published public private(set) var isUpdatingYtDlp: Bool = false
    @Published public private(set) var justCompletedFlash: Bool = false

    public var onActivateWindowRequest: (() -> Void)?
    public var onRunModeChanged: ((AppRunMode) -> Void)?

    public let toolPaths: ToolPaths
    private let defaults: UserDefaults

    private enum DefaultsKey {
        static let preset = "RMConnect.selectedPreset"
        static let themeMode = "RMConnect.themeMode"
        static let appRunMode = "RMConnect.appRunMode"
        static let cookieBrowser = "RMConnect.cookieBrowser"
        static let cookiesFilePath = "RMConnect.cookiesFilePath"
        static let outputFolder = "RMConnect.outputFolder"
        static let folderRoutingJSON = "RMConnect.folderRoutingJSON"
        static let customizationJSON = "RMConnect.customizationJSON"
        static let keepRunningInMenuBar = "RMConnect.keepRunningInMenuBar"
        static let autoBringToFrontOnGrab = "RMConnect.autoBringToFrontOnGrab"
        static let autoMonitorClipboard = "RMConnect.autoMonitorClipboard"
        static let launchAtLogin = "RMConnect.launchAtLogin"
        static let duplicateGuardEnabled = "RMConnect.duplicateGuardEnabled"
        static let playSoundOnFinish = "RMConnect.playSoundOnFinish"
        static let hasUnlockedCreatorGate = "RMConnect.hasUnlockedCreatorGate"

        // Legacy fallback keys
        static let legacyIZZPreset = "IZZVideo.selectedPreset"
        static let legacyIZZCookieBrowser = "IZZVideo.cookieBrowser"
        static let legacyIZZCookiesFilePath = "IZZVideo.cookiesFilePath"
        static let legacyIZZOutputFolder = "IZZVideo.outputFolder"
        static let legacyIZZFolderRouting = "IZZVideo.folderRoutingJSON"
        static let legacyIZZCustomization = "IZZVideo.customizationJSON"
        static let legacyPreset = "EditsGrab.selectedPreset"
        static let legacyCookieBrowser = "EditsGrab.cookieBrowser"
        static let legacyCookiesFilePath = "EditsGrab.cookiesFilePath"
        static let legacyOutputFolder = "EditsGrab.outputFolder"
    }

    private var autoFetchTask: Task<Void, Never>?
    private var activeFetchTask: Task<Void, Never>?
    private var activeFetchHandle: ActiveProcessHandle?
    private var activeDownloadTask: Task<Void, Never>?
    private var activeDownloadHandle: ActiveProcessHandle?
    private var thumbnailTask: Task<Void, Never>?
    private var clipboardTask: Task<Void, Never>?
    private var lastObservedPasteboardCount: Int = NSPasteboard.general.changeCount
    private var bridgeServer: LocalBridgeServer?

    private var isApplyingExtensionState = false
    private var lastDeepLinkURL: String?
    private var lastDeepLinkAt: Date?
    private var lastFetchedKey: String?
    private var capturedOutputPath: String?
    private var activeDownloadLines: [String] = []
    private var streamIndex: Int = 0
    private var currentStreamLabel: String = "Downloading…"
    private var highestOverallFraction: Double = 0
    private var lastProgressUpdateTime: CFAbsoluteTime = 0
    private var lastLoggedMilestone: Int = -1
    private var activeDownloadPresetIsAudioOnly: Bool = false
    private var activeDownloadExpectsDualStreams: Bool = false
    private var failedLocalCookieBrowsers: [CookieBrowser: Date] = [:]
    private var metadataCache: [String: VideoMetadata] = [:]
    private let thumbnailCache: NSCache<NSURL, NSImage> = {
        let cache = NSCache<NSURL, NSImage>()
        cache.countLimit = 48
        return cache
    }()
    private var completionFlashTask: Task<Void, Never>?
    private let manageLoginItem: Bool
    private var requestReferer: String?
    private var requestUserAgent: String?
    private var requestPageTitle: String?
    private var requestFallbackStreams: [String] = []

    public init(
        toolPaths: ToolPaths = ToolPaths(),
        defaults: UserDefaults = .standard,
        startBrowserBridge: Bool = false
    ) {
        self.toolPaths = toolPaths
        self.defaults = defaults

        if let rawPreset = defaults.string(forKey: DefaultsKey.preset)
            ?? defaults.string(forKey: DefaultsKey.legacyIZZPreset)
            ?? defaults.string(forKey: DefaultsKey.legacyPreset),
           let savedPreset = FormatPreset(rawValue: rawPreset) {
            self.selectedPreset = savedPreset
        } else {
            self.selectedPreset = .bestMP4
        }

        if let rawTheme = defaults.string(forKey: DefaultsKey.themeMode),
           let savedTheme = AppThemeMode.fromWireValue(rawTheme) {
            self.themeMode = savedTheme
        } else {
            self.themeMode = .electricGlass
        }

        if let rawMode = defaults.string(forKey: DefaultsKey.appRunMode),
           let savedMode = AppRunMode(rawValue: rawMode) {
            self.appRunMode = savedMode
        } else {
            self.appRunMode = .windowAndMenuBar
        }

        if let rawCookie = defaults.string(forKey: DefaultsKey.cookieBrowser)
            ?? defaults.string(forKey: DefaultsKey.legacyIZZCookieBrowser)
            ?? defaults.string(forKey: DefaultsKey.legacyCookieBrowser),
           let savedCookie = CookieBrowser(rawValue: rawCookie) {
            self.cookieBrowser = savedCookie
        } else {
            self.cookieBrowser = .chrome
        }

        self.cookiesFilePath = defaults.string(forKey: DefaultsKey.cookiesFilePath)
            ?? defaults.string(forKey: DefaultsKey.legacyIZZCookiesFilePath)
            ?? defaults.string(forKey: DefaultsKey.legacyCookiesFilePath)
            ?? ""

        let fallbackDownloads = Self.defaultDownloadsPath()
        let baseOutput = (defaults.string(forKey: DefaultsKey.outputFolder)
            ?? defaults.string(forKey: DefaultsKey.legacyIZZOutputFolder)
            ?? defaults.string(forKey: DefaultsKey.legacyOutputFolder))
            .flatMap { $0.isEmpty ? nil : $0 } ?? fallbackDownloads

        if let routingData = defaults.data(forKey: DefaultsKey.folderRoutingJSON)
            ?? defaults.data(forKey: DefaultsKey.legacyIZZFolderRouting),
           let decodedRouting = try? JSONDecoder().decode(FolderRoutingConfig.self, from: routingData) {
            self.folderRouting = decodedRouting
        } else {
            self.folderRouting = FolderRoutingConfig(defaultFolder: baseOutput)
        }

        if let custData = defaults.data(forKey: DefaultsKey.customizationJSON)
            ?? defaults.data(forKey: DefaultsKey.legacyIZZCustomization),
           let decodedCust = try? JSONDecoder().decode(DownloadCustomization.self, from: custData) {
            self.customization = decodedCust
        } else {
            self.customization = DownloadCustomization()
        }

        if defaults.object(forKey: DefaultsKey.keepRunningInMenuBar) != nil {
            self.keepRunningInMenuBar = defaults.bool(forKey: DefaultsKey.keepRunningInMenuBar)
        } else {
            self.keepRunningInMenuBar = true
        }

        // Silent extension download in Menu Bar by default (never steals window focus unless enabled)
        if defaults.object(forKey: DefaultsKey.autoBringToFrontOnGrab) != nil {
            self.autoBringToFrontOnGrab = defaults.bool(forKey: DefaultsKey.autoBringToFrontOnGrab)
        } else {
            self.autoBringToFrontOnGrab = false
        }

        if defaults.object(forKey: DefaultsKey.autoMonitorClipboard) != nil {
            self.autoMonitorClipboard = defaults.bool(forKey: DefaultsKey.autoMonitorClipboard)
        } else {
            self.autoMonitorClipboard = false
        }

        let isTestEnv = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        self.manageLoginItem = startBrowserBridge && !isTestEnv

        if defaults.object(forKey: DefaultsKey.launchAtLogin) != nil {
            self.launchAtLogin = defaults.bool(forKey: DefaultsKey.launchAtLogin)
        } else {
            self.launchAtLogin = true
        }

        if defaults.object(forKey: DefaultsKey.duplicateGuardEnabled) != nil {
            self.duplicateGuardEnabled = defaults.bool(forKey: DefaultsKey.duplicateGuardEnabled)
        } else {
            self.duplicateGuardEnabled = false
        }

        if defaults.object(forKey: DefaultsKey.playSoundOnFinish) != nil {
            self.playSoundOnFinish = defaults.bool(forKey: DefaultsKey.playSoundOnFinish)
        } else {
            self.playSoundOnFinish = true
        }

        if defaults.object(forKey: DefaultsKey.hasUnlockedCreatorGate) != nil {
            self.hasUnlockedCreatorGate = defaults.bool(forKey: DefaultsKey.hasUnlockedCreatorGate)
        } else {
            self.hasUnlockedCreatorGate = false
        }

        if self.manageLoginItem && !self.hasUnlockedCreatorGate {
            self.isWelcomeGatePresented = true
        }

        loadDownloadHistory()

        if self.manageLoginItem {
            AppLoginItemManager.sync(enabled: self.launchAtLogin)
        }
        if startBrowserBridge {
            self.startBrowserBridge()
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                self?.refreshYtDlpVersion()
            }
        }
        updateClipboardMonitorState()
    }

    public static func defaultDownloadsPath() -> String {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path
            ?? (NSHomeDirectory() + "/Downloads")
    }

    // Backwards-compatible accessor for existing tests and views
    public var outputFolderPath: String {
        get { folderRouting.defaultFolder }
        set { folderRouting.defaultFolder = newValue }
    }

    public var resolvedDestination: (category: FolderRoutingCategory, path: String, isCustomRoute: Bool) {
        folderRouting.resolvedDestination(for: selectedPreset, metadata: metadata)
    }

    public var activeOutputFolderPath: String {
        resolvedDestination.path
    }

    public var isOutputFolderAvailable: Bool {
        var isDir: ObjCBool = false
        let path = activeOutputFolderPath
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }

    public var isExternalVolumeOutput: Bool {
        activeOutputFolderPath.hasPrefix("/Volumes/")
    }

    public var displayOutputFolder: String {
        Self.abbreviatedDisplayPath(activeOutputFolderPath)
    }

    public static func abbreviatedDisplayPath(_ path: String) -> String {
        let home = NSHomeDirectory()
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + String(path.dropFirst(home.count))
        }
        return path
    }

    public var hasValidCookiesFile: Bool {
        !cookiesFilePath.isEmpty && FileManager.default.isReadableFile(atPath: cookiesFilePath)
    }

    public var displayCookiesFileName: String {
        guard !cookiesFilePath.isEmpty else { return "No cookies.txt selected" }
        return URL(fileURLWithPath: cookiesFilePath).lastPathComponent
    }

    public var canFetchInfo: Bool {
        toolPaths.ytDlpAvailable && YTDLPParser.isValidSupportedURL(urlInput)
    }

    public var canStartDownload: Bool {
        toolPaths.ytDlpAvailable && !stage.isActive && YTDLPParser.isValidSupportedURL(urlInput)
    }

    public var canEnqueueOrDownload: Bool {
        toolPaths.ytDlpAvailable && YTDLPParser.isValidSupportedURL(urlInput)
    }

    public func completeCreatorUnlock() {
        hasUnlockedCreatorGate = true
        isWelcomeGatePresented = false
    }

    public func previewWelcomeGate() {
        isWelcomeGatePresented = true
    }

    public func matchingHistoryItem(for rawURL: String) -> DownloadHistoryItem? {
        let normalized = YTDLPParser.normalizedURLString(rawURL)
        guard !normalized.isEmpty else { return nil }
        return downloadHistory.first {
            YTDLPParser.normalizedURLString($0.url).caseInsensitiveCompare(normalized) == .orderedSame
        }
    }

    public func copyLastOutputPathToClipboard() {
        if case .completed(let path) = stage, let path {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(path, forType: .string)
            appendLog(level: .info, message: "Copied output file path: \(path)")
        }
    }

    @discardableResult
    public func enqueueBatchURLs(_ rawText: String, preset: FormatPreset? = nil, sourceLabel: String = "Batch Import") -> Int {
        let urls = YTDLPParser.extractBatchURLs(from: rawText)
        guard !urls.isEmpty else { return 0 }

        var added = 0
        let targetPreset = preset ?? selectedPreset
        for url in urls {
            if duplicateGuardEnabled, matchingHistoryItem(for: url) != nil {
                appendLog(level: .info, message: "Skipped duplicate (already in history): \(url)")
                continue
            }
            if downloadQueue.contains(where: { $0.url == url }) { continue }

            let item = QueuedGrabRequest(
                url: url,
                preset: targetPreset,
                sourceLabel: sourceLabel,
                pageTitle: nil,
                fallbackStreams: []
            )
            enqueuePreparedItem(item)
            added += 1
        }

        if added > 0 {
            appendLog(level: .info, message: "Added \(added) link(s) to queue from \(sourceLabel).")
            if !stage.isActive {
                processNextQueuedGrabIfNeeded()
            }
        }
        return added
    }

    @discardableResult
    public func handleDroppedText(_ rawText: String) -> Bool {
        let urls = YTDLPParser.extractBatchURLs(from: rawText)
        guard !urls.isEmpty else { return false }
        if urls.count == 1 && !stage.isActive {
            urlInput = urls[0]
            fetchInfo(force: true)
            return true
        }
        return enqueueBatchURLs(urls.joined(separator: "\n"), sourceLabel: "Drag & Drop") > 0
    }

    public func enqueueOrDownloadCurrentURL() {
        let normalized = YTDLPParser.normalizedURLString(urlInput)
        guard YTDLPParser.isValidSupportedURL(normalized) else {
            return
        }
        if !stage.isActive {
            startDownload()
            return
        }

        let cookieSettings = effectiveCookieSettings()
        let item = QueuedGrabRequest(
            url: normalized,
            preset: selectedPreset,
            sourceLabel: "App Queue",
            extensionCookiesPath: cookieSettings.browser == .cookiesFile ? cookieSettings.filePath : nil,
            extensionCookieCount: 0,
            referer: requestReferer,
            userAgent: requestUserAgent,
            pageTitle: metadata?.title ?? requestPageTitle,
            thumbnailURL: metadata?.thumbnailURL?.absoluteString,
            platform: metadata?.platform,
            fallbackStreams: requestFallbackStreams,
            cachedMetadata: metadata
        )
        let pos = enqueuePreparedItem(item)
        appendLog(level: .info, message: "Added to Queue (#\(pos)) [\(selectedPreset.shortLabel)]: \(item.pageTitle ?? normalized)")

        autoFetchTask?.cancel()
        isApplyingExtensionState = true
        urlInput = ""
        metadata = nil
        thumbnailImage = nil
        fetchErrorMessage = nil
        lastFetchedKey = nil
        isApplyingExtensionState = false
    }

    public var canDownloadThumbnail: Bool {
        metadata?.thumbnailURL != nil && !isDownloadingThumbnail
    }

    public func openCreatorInstagram() {
        NSWorkspace.shared.open(Self.creatorInstagramURL)
    }

    public func chooseCookiesFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.plainText, .item]
        panel.prompt = "Select cookies.txt"
        panel.message = "Choose a Netscape-format cookies.txt exported from your browser (works for Instagram, X, YouTube)."

        if panel.runModal() == .OK, let selectedURL = panel.url {
            cookiesFilePath = selectedURL.path
            cookieBrowser = .cookiesFile
            if YTDLPParser.isValidSupportedURL(urlInput) && !stage.isActive {
                fetchInfo(force: true)
            }
        }
    }

    public func handleURLTextChanged(_ newValue: String) {
        autoFetchTask?.cancel()
        fetchErrorMessage = nil
        lastSavedThumbnailPath = nil
        thumbnailStatusMessage = nil
        if case .failed = stage {
            stage = .idle
        }

        if !isApplyingExtensionState {
            requestReferer = nil
            requestUserAgent = nil
            requestPageTitle = nil
            requestFallbackStreams = []
        }

        let normalized = YTDLPParser.normalizedURLString(newValue)
        if normalized.isEmpty {
            metadata = nil
            thumbnailImage = nil
            lastFetchedKey = nil
            cookieFallbackNotice = nil
            return
        }

        guard YTDLPParser.isValidSupportedURL(normalized) else {
            return
        }

        let fetchKey = "\(normalized)|\(cookieBrowser.rawValue)|\(cookiesFilePath)"
        guard fetchKey != lastFetchedKey else { return }

        // Snappy auto-preview right as link is pasted or typed
        autoFetchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(90))
            guard !Task.isCancelled, let self else { return }
            self.fetchInfo(force: false)
        }
    }

    public func pasteFromClipboardAndFetch() {
        guard let clip = NSPasteboard.general.string(forType: .string)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !clip.isEmpty else {
            return
        }
        requestReferer = nil
        requestUserAgent = nil
        requestPageTitle = nil
        requestFallbackStreams = []
        urlInput = clip
        if YTDLPParser.isValidSupportedURL(clip) {
            autoFetchTask?.cancel()
            fetchInfo(force: true)
        }
    }

    public func clearExtensionCookies() {
        extensionCookiesPath = nil
        extensionCookiesSummary = nil
        lastFetchedKey = nil
    }

    public func clearURL() {
        autoFetchTask?.cancel()
        activeFetchHandle?.cancel()
        activeFetchTask?.cancel()
        thumbnailTask?.cancel()
        urlInput = ""
        metadata = nil
        thumbnailImage = nil
        fetchErrorMessage = nil
        cookieFallbackNotice = nil
        extensionCookiesPath = nil
        extensionCookiesSummary = nil
        lastSavedThumbnailPath = nil
        thumbnailStatusMessage = nil
        requestReferer = nil
        requestUserAgent = nil
        requestPageTitle = nil
        requestFallbackStreams = []
        isFetchingInfo = false
        lastFetchedKey = nil
        if case .failed = stage {
            stage = .idle
        }
    }

    private func effectiveCookieSettings() -> (browser: CookieBrowser, filePath: String?, displayName: String) {
        if let extensionCookiesPath,
           !extensionCookiesPath.isEmpty,
           FileManager.default.isReadableFile(atPath: extensionCookiesPath) {
            return (.cookiesFile, extensionCookiesPath, extensionCookiesSummary ?? "Browser Extension")
        }
        if let failedAt = failedLocalCookieBrowsers[cookieBrowser],
           Date().timeIntervalSince(failedAt) < 600 {
            return (.none, nil, cookieBrowser.displayName)
        }
        return (cookieBrowser, cookiesFilePath, cookieBrowser.displayName)
    }

    public func fetchInfo(force: Bool = true) {
        let normalized = YTDLPParser.normalizedURLString(urlInput)
        guard YTDLPParser.isValidSupportedURL(normalized) else {
            fetchErrorMessage = "Enter a valid HTTP/HTTPS website or video URL."
            return
        }
        guard toolPaths.ytDlpAvailable else {
            fetchErrorMessage = "yt-dlp binary not found."
            return
        }
        let cookieSettings = effectiveCookieSettings()
        if cookieSettings.browser == .cookiesFile &&
            (cookieSettings.filePath?.isEmpty != false ||
             !FileManager.default.isReadableFile(atPath: cookieSettings.filePath ?? "")) {
            fetchErrorMessage = "No readable cookies.txt file selected. Click 'Choose cookies.txt…' or install Browser Extension."
            return
        }

        let fetchKey = "\(normalized)|\(cookieSettings.browser.rawValue)|\(cookieSettings.filePath ?? "")|\(requestReferer ?? "")"
        if !force && fetchKey == lastFetchedKey && (isFetchingInfo || metadata != nil) {
            return
        }

        if !force, let cached = metadataCache[normalized] {
            metadata = cached
            fetchErrorMessage = nil
            isFetchingInfo = false
            lastFetchedKey = fetchKey
            loadThumbnail(from: cached.thumbnailURL)
            return
        }

        autoFetchTask?.cancel()
        activeFetchHandle?.cancel()
        activeFetchTask?.cancel()
        thumbnailTask?.cancel()

        fetchErrorMessage = nil
        cookieFallbackNotice = nil
        if case .failed = stage {
            stage = .idle
        }
        isFetchingInfo = true
        lastFetchedKey = fetchKey

        let requestedBrowser = cookieSettings.browser
        let requestedBrowserLabel = cookieSettings.displayName
        let requestedCookiesFile = cookieSettings.filePath
        let referer = requestReferer
        let userAgent = requestUserAgent
        let fallbackStreams = requestFallbackStreams
        let ytDlpPath = toolPaths.ytDlpPath
        let ffmpegLocation = toolPaths.ffmpegDirectoryPath
        let env = YTDLPParser.buildEnvironment(additionalBinDirectory: toolPaths.bundledBinDirectory)

        activeFetchTask = Task { [weak self] in
            guard let self else { return }
            do {
                var outcome = try await self.runFetchPassWithCookieFallback(
                    targetURL: normalized,
                    requestedBrowser: requestedBrowser,
                    requestedBrowserLabel: requestedBrowserLabel,
                    cookiesFilePath: requestedCookiesFile,
                    referer: referer,
                    userAgent: userAgent,
                    ytDlpPath: ytDlpPath,
                    ffmpegLocation: ffmpegLocation,
                    environment: env
                )
                guard !outcome.cancelled else {
                    self.isFetchingInfo = false
                    return
                }

                if outcome.exitCode != 0 &&
                    (YTDLPParser.isExtractorFallbackEligibleError(outcome.stderrLines) || LinkedInFallbackResolver.isLinkedInURL(normalized)) {
                    for streamURL in fallbackStreams.prefix(3) where streamURL != normalized {
                        self.appendLog(level: .info, message: "Trying sniffed stream for preview: \(streamURL)")
                        let fallbackOutcome = try await self.runFetchPassWithCookieFallback(
                            targetURL: streamURL,
                            requestedBrowser: requestedBrowser,
                            requestedBrowserLabel: requestedBrowserLabel,
                            cookiesFilePath: requestedCookiesFile,
                            referer: referer ?? (LinkedInFallbackResolver.isLinkedInURL(normalized) ? "https://www.linkedin.com/" : normalized),
                            userAgent: userAgent,
                            ytDlpPath: ytDlpPath,
                            ffmpegLocation: ffmpegLocation,
                            environment: env
                        )
                        guard !fallbackOutcome.cancelled else {
                            self.isFetchingInfo = false
                            return
                        }
                        outcome = fallbackOutcome
                        if outcome.exitCode == 0 {
                            self.isApplyingExtensionState = true
                            self.urlInput = streamURL
                            self.requestReferer = referer ?? (LinkedInFallbackResolver.isLinkedInURL(normalized) ? "https://www.linkedin.com/" : normalized)
                            self.isApplyingExtensionState = false
                            break
                        }
                    }
                }

                if outcome.exitCode != 0 && LinkedInFallbackResolver.isLinkedInURL(normalized) {
                    self.appendLog(level: .info, message: "Resolving LinkedIn media stream via native fallback…")
                    if let liResolved = await LinkedInFallbackResolver.resolve(
                        urlString: normalized,
                        cookiesFilePath: requestedCookiesFile,
                        referer: referer ?? normalized,
                        userAgent: userAgent
                    ) {
                        let meta = LinkedInFallbackResolver.syntheticMetadata(from: liResolved)
                        self.metadataCache[normalized] = meta
                        self.metadata = meta
                        self.fetchErrorMessage = nil
                        self.isFetchingInfo = false
                        self.requestPageTitle = liResolved.title
                        self.requestReferer = "https://www.linkedin.com/"
                        for stream in liResolved.allStreamURLs.reversed() where !self.requestFallbackStreams.contains(stream) {
                            self.requestFallbackStreams.insert(stream, at: 0)
                        }
                        self.appendLog(level: .info, message: "LinkedIn stream ready: \(meta.title) (\(liResolved.allStreamURLs.count) stream(s))")
                        self.loadThumbnail(from: meta.thumbnailURL)
                        return
                    }
                }

                if outcome.exitCode == 0 {
                    let parsed = try YTDLPParser.parseMetadata(from: outcome.stdoutData)
                    self.metadataCache[normalized] = parsed
                    self.metadata = parsed
                    self.fetchErrorMessage = nil
                    self.isFetchingInfo = false
                    self.appendLog(level: .info, message: "Preview ready: \(parsed.title) (\(parsed.resolutionLabel ?? parsed.durationDisplay))")
                    self.loadThumbnail(from: parsed.thumbnailURL)
                } else {
                    self.metadata = nil
                    self.thumbnailImage = nil
                    self.isFetchingInfo = false
                    self.lastFetchedKey = nil
                    self.fetchErrorMessage = YTDLPParser.friendlyErrorMessage(
                        from: outcome.stderrLines,
                        exitCode: outcome.exitCode,
                        requestedBrowserName: requestedBrowserLabel,
                        usedDirectFallback: outcome.usedDirectFallback
                    )
                }
            } catch is CancellationError {
                self.isFetchingInfo = false
            } catch {
                self.isFetchingInfo = false
                self.lastFetchedKey = nil
                self.fetchErrorMessage = error.localizedDescription
                self.appendLog(level: .error, message: error.localizedDescription)
            }
        }
    }

    private func runFetchPassWithCookieFallback(
        targetURL: String,
        requestedBrowser: CookieBrowser,
        requestedBrowserLabel: String,
        cookiesFilePath: String?,
        referer: String?,
        userAgent: String?,
        ytDlpPath: String,
        ffmpegLocation: String,
        environment: [String: String]
    ) async throws -> (exitCode: Int32, stdoutData: Data, stderrLines: [String], usedDirectFallback: Bool, cancelled: Bool) {
        var usedDirectFallback = false

        var args = YTDLPParser.buildInfoArguments(
            url: targetURL,
            cookies: requestedBrowser,
            cookiesFilePath: cookiesFilePath,
            ffmpegLocation: ffmpegLocation,
            referer: referer,
            userAgent: userAgent
        )
        appendLog(level: .command, message: "$ " + YTDLPParser.shellCommandPreview(executable: ytDlpPath, arguments: args))

        var handle = ActiveProcessHandle()
        activeFetchHandle = handle
        var result = try await ProcessRunner.runBuffered(
            executable: ytDlpPath,
            arguments: args,
            environment: environment,
            handle: handle
        )
        if Task.isCancelled || handle.isCancelled {
            return (result.exitCode, result.stdoutData, [], usedDirectFallback, true)
        }

        var stderrLines = Self.parseStderrLines(from: result.stderrData)
        logStderrLines(stderrLines)

        let canRetryWithoutCookies = requestedBrowser != .none && requestedBrowser != .cookiesFile
        if result.exitCode != 0 && canRetryWithoutCookies && YTDLPParser.isLocalCookieAccessError(stderrLines) {
            failedLocalCookieBrowsers[requestedBrowser] = Date()
            appendLog(
                level: .warning,
                message: "\(requestedBrowserLabel) cookies unavailable locally — retrying directly without cookies…"
            )
            usedDirectFallback = true
            cookieFallbackNotice = "\(requestedBrowserLabel) cookies blocked/missing — ran without cookies"

            args = YTDLPParser.buildInfoArguments(
                url: targetURL,
                cookies: .none,
                ffmpegLocation: ffmpegLocation,
                referer: referer,
                userAgent: userAgent
            )
            appendLog(level: .command, message: "$ " + YTDLPParser.shellCommandPreview(executable: ytDlpPath, arguments: args))

            handle = ActiveProcessHandle()
            activeFetchHandle = handle
            result = try await ProcessRunner.runBuffered(
                executable: ytDlpPath,
                arguments: args,
                environment: environment,
                handle: handle
            )
            if Task.isCancelled || handle.isCancelled {
                return (result.exitCode, result.stdoutData, [], usedDirectFallback, true)
            }

            stderrLines = Self.parseStderrLines(from: result.stderrData)
            logStderrLines(stderrLines)
        }

        return (result.exitCode, result.stdoutData, stderrLines, usedDirectFallback, false)
    }

    public func downloadCurrentThumbnail(revealAfterSave: Bool = true) {
        guard let meta = metadata, let thumbURL = meta.thumbnailURL, !isDownloadingThumbnail else { return }

        let targetDir = folderRouting.resolvedThumbnailDirectory(fallbackVideoPath: activeOutputFolderPath)
        isDownloadingThumbnail = true
        thumbnailStatusMessage = nil

        Task { [weak self] in
            guard let self else { return }
            defer { self.isDownloadingThumbnail = false }
            await self.saveThumbnailAsset(
                from: thumbURL,
                title: meta.title,
                fallbackID: meta.id,
                targetDir: targetDir,
                revealAfterSave: revealAfterSave
            )
        }
    }

    private func saveThumbnailAsset(
        from thumbURL: URL,
        title: String,
        fallbackID: String,
        targetDir: String,
        revealAfterSave: Bool
    ) async {
        let ffmpegPath = toolPaths.ffmpegPath
        let ffmpegAvailable = toolPaths.ffmpegAvailable
        let safeTitle = YTDLPParser.sanitizedOutputFilename(title) ?? "RM-Connect-\(fallbackID)"
        let env = YTDLPParser.buildEnvironment(additionalBinDirectory: toolPaths.bundledBinDirectory)

        do {
            try FileManager.default.createDirectory(atPath: targetDir, withIntermediateDirectories: true)

            var req = URLRequest(url: thumbURL, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 20)
            req.setValue(
                "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Safari/605.1.15",
                forHTTPHeaderField: "User-Agent"
            )
            let (data, _) = try await URLSession.shared.data(for: req)

            let finalURL = URL(fileURLWithPath: targetDir, isDirectory: true)
                .appendingPathComponent("\(safeTitle) - Thumbnail.jpg")

            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("rm-thumb-\(UUID().uuidString).img")
            try data.write(to: tempURL)
            defer { try? FileManager.default.removeItem(at: tempURL) }

            var wroteJPG = false
            if ffmpegAvailable {
                let conv = try await ProcessRunner.runBuffered(
                    executable: ffmpegPath,
                    arguments: ["-y", "-i", tempURL.path, "-q:v", "2", finalURL.path],
                    environment: env,
                    handle: ActiveProcessHandle()
                )
                if conv.exitCode == 0 && FileManager.default.fileExists(atPath: finalURL.path) {
                    wroteJPG = true
                }
            }

            if !wroteJPG {
                if let img = NSImage(data: data),
                   let tiff = img.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let jpgData = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.94]) {
                    try jpgData.write(to: finalURL)
                    wroteJPG = true
                } else {
                    let fallbackExt = thumbURL.pathExtension.isEmpty ? "jpg" : thumbURL.pathExtension
                    let rawOut = URL(fileURLWithPath: targetDir, isDirectory: true)
                        .appendingPathComponent("\(safeTitle) - Thumbnail.\(fallbackExt)")
                    try data.write(to: rawOut)
                    self.lastSavedThumbnailPath = rawOut.path
                    self.thumbnailStatusMessage = "Saved thumbnail"
                    self.appendLog(level: .info, message: "Saved thumbnail: \(rawOut.path)")
                    if revealAfterSave {
                        NSWorkspace.shared.activateFileViewerSelecting([rawOut])
                    }
                    return
                }
            }

            self.lastSavedThumbnailPath = finalURL.path
            self.thumbnailStatusMessage = "Thumbnail saved"
            self.appendLog(level: .info, message: "Saved thumbnail: \(finalURL.path)")
            if revealAfterSave {
                NSWorkspace.shared.activateFileViewerSelecting([finalURL])
            }
        } catch {
            self.thumbnailStatusMessage = "Thumbnail save failed"
            self.appendLog(level: .error, message: "Thumbnail download failed: \(error.localizedDescription)")
        }
    }

    private func grabThumbnailSilently(
        targetURL: String,
        cookiesPath: String?,
        referer: String?,
        userAgent: String?,
        pageTitle: String?,
        sourceLabel: String
    ) {
        let targetDir = folderRouting.resolvedThumbnailDirectory(fallbackVideoPath: activeOutputFolderPath)
        appendLog(level: .info, message: "Thumbnail JPG requested from \(sourceLabel): \(targetURL)")

        if let meta = metadata,
           (meta.webpageURL == targetURL || YTDLPParser.normalizedURLString(urlInput) == targetURL),
           let thumbURL = meta.thumbnailURL {
            isDownloadingThumbnail = true
            Task { [weak self] in
                guard let self else { return }
                defer { self.isDownloadingThumbnail = false }
                await self.saveThumbnailAsset(
                    from: thumbURL,
                    title: meta.title,
                    fallbackID: meta.id,
                    targetDir: targetDir,
                    revealAfterSave: self.autoBringToFrontOnGrab
                )
            }
            return
        }

        guard toolPaths.ytDlpAvailable else { return }
        isDownloadingThumbnail = true
        thumbnailStatusMessage = nil

        let ytDlpPath = toolPaths.ytDlpPath
        let ffmpegDir = toolPaths.ffmpegDirectoryPath
        let env = YTDLPParser.buildEnvironment(additionalBinDirectory: toolPaths.bundledBinDirectory)
        let activeCookieMode: CookieBrowser = cookiesPath != nil ? .cookiesFile : cookieBrowser
        let activeCookieFile: String? = cookiesPath ?? (cookiesFilePath.isEmpty ? nil : cookiesFilePath)

        Task { [weak self] in
            guard let self else { return }
            defer { self.isDownloadingThumbnail = false }

            let args = YTDLPParser.buildInfoArguments(
                url: targetURL,
                cookies: activeCookieMode,
                cookiesFilePath: activeCookieFile,
                ffmpegLocation: ffmpegDir,
                referer: referer,
                userAgent: userAgent
            )

            do {
                var result = try await ProcessRunner.runBuffered(
                    executable: ytDlpPath,
                    arguments: args,
                    environment: env,
                    handle: ActiveProcessHandle()
                )
                if result.exitCode != 0 && activeCookieMode != .none {
                    let directArgs = YTDLPParser.buildInfoArguments(
                        url: targetURL,
                        cookies: .none,
                        cookiesFilePath: nil,
                        ffmpegLocation: ffmpegDir,
                        referer: referer,
                        userAgent: userAgent
                    )
                    result = try await ProcessRunner.runBuffered(
                        executable: ytDlpPath,
                        arguments: directArgs,
                        environment: env,
                        handle: ActiveProcessHandle()
                    )
                }

                guard result.exitCode == 0 else {
                    if LinkedInFallbackResolver.isLinkedInURL(targetURL),
                       let liResolved = await LinkedInFallbackResolver.resolve(
                           urlString: targetURL,
                           cookiesFilePath: activeCookieFile,
                           referer: referer ?? targetURL,
                           userAgent: userAgent
                       ),
                       let liThumb = liResolved.thumbnailURL {
                        await self.saveThumbnailAsset(
                            from: liThumb,
                            title: pageTitle ?? liResolved.title,
                            fallbackID: liResolved.id,
                            targetDir: targetDir,
                            revealAfterSave: self.autoBringToFrontOnGrab
                        )
                        return
                    }
                    self.thumbnailStatusMessage = "Thumbnail fetch failed"
                    return
                }

                let meta = try YTDLPParser.parseMetadata(from: result.stdoutData)
                guard let thumbURL = meta.thumbnailURL else {
                    self.thumbnailStatusMessage = "No thumbnail URL found"
                    return
                }
                await self.saveThumbnailAsset(
                    from: thumbURL,
                    title: meta.title.isEmpty ? (pageTitle ?? targetURL) : meta.title,
                    fallbackID: meta.id,
                    targetDir: targetDir,
                    revealAfterSave: self.autoBringToFrontOnGrab
                )
            } catch {
                self.thumbnailStatusMessage = "Thumbnail fetch failed"
                self.appendLog(level: .error, message: "Thumbnail fetch error: \(error.localizedDescription)")
            }
        }
    }

    public func startDownload() {
        let normalized = YTDLPParser.normalizedURLString(urlInput)
        guard YTDLPParser.isValidSupportedURL(normalized) else {
            stage = .failed(message: "Enter a valid video URL first.")
            return
        }
        guard toolPaths.ytDlpAvailable else {
            stage = .failed(message: "yt-dlp binary not found.")
            return
        }
        let cookieSettings = effectiveCookieSettings()
        if cookieSettings.browser == .cookiesFile &&
            (cookieSettings.filePath?.isEmpty != false ||
             !FileManager.default.isReadableFile(atPath: cookieSettings.filePath ?? "")) {
            stage = .failed(message: "No readable cookies.txt file selected.")
            return
        }
        guard !stage.isActive else { return }

        let route = resolvedDestination
        let outputDir = route.path
        if !FileManager.default.fileExists(atPath: outputDir) {
            if outputDir.hasPrefix("/Volumes/") && !FileManager.default.fileExists(atPath: "/Volumes/") {
                stage = .failed(message: "Output folder unavailable (\(outputDir)).")
                return
            }
            do {
                try FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)
            } catch {
                stage = .failed(message: "Cannot access \(route.category.shortTag) (\(outputDir)): \(error.localizedDescription)")
                return
            }
        }

        autoFetchTask?.cancel()
        fetchErrorMessage = nil
        capturedOutputPath = nil
        activeDownloadLines.removeAll()
        streamIndex = 0
        highestOverallFraction = 0
        lastProgressUpdateTime = 0
        lastLoggedMilestone = -1
        activeDownloadPresetIsAudioOnly = selectedPreset.isAudioOnly
        let lowerURL = normalized.lowercased()
        activeDownloadExpectsDualStreams = !selectedPreset.isAudioOnly &&
            (lowerURL.contains("youtube.com") || lowerURL.contains("youtu.be") || lowerURL.contains("vimeo.com") || lowerURL.contains("twitch.tv"))
        currentStreamLabel = selectedPreset.isAudioOnly
            ? "Downloading audio → \(route.category.shortTag)…"
            : "Downloading → \(route.category.shortTag)…"

        stage = .downloading
        progress = DownloadProgress(
            fraction: 0,
            percentText: "0%",
            speedText: "--",
            etaText: "--",
            sizeText: "",
            stageText: "Preparing (\(route.category.shortTag))…",
            isIndeterminate: true
        )

        let requestedBrowser = cookieSettings.browser
        let requestedBrowserLabel = cookieSettings.displayName
        let requestedCookiesFile = cookieSettings.filePath
        let preset = selectedPreset
        let activeCustomization = customization
        let isLinkedInTarget = LinkedInFallbackResolver.isLinkedInURL(normalized) || LinkedInFallbackResolver.isLinkedInCDNStream(normalized)
        let referer = requestReferer ?? (isLinkedInTarget ? "https://www.linkedin.com/" : nil)
        let userAgent = requestUserAgent
        let pageTitle = requestPageTitle
        let fallbackStreams = requestFallbackStreams
        let ytDlpPath = toolPaths.ytDlpPath
        let ffmpegLocation = toolPaths.ffmpegDirectoryPath
        let env = YTDLPParser.buildEnvironment(additionalBinDirectory: toolPaths.bundledBinDirectory)
        let titleSnapshot = metadata?.title ?? requestPageTitle ?? normalized
        let platformSnapshot = metadata?.platform ?? (isLinkedInTarget ? "LinkedIn" : "Web")
        let routeLabel = route.category.shortTag

        activeDownloadTask = Task { [weak self] in
            guard let self else { return }

            do {
                var effectiveStreams = fallbackStreams
                var resolvedTitleOverride = pageTitle
                let lowerNorm = normalized.lowercased()
                let isNonPermalinkLinkedInFeed = LinkedInFallbackResolver.isLinkedInURL(normalized) &&
                    !lowerNorm.contains("/posts/") &&
                    !lowerNorm.contains("/learning/") &&
                    !lowerNorm.contains("urn:li:activity:")

                var result: (exitCode: Int32, usedDirectFallback: Bool, cancelled: Bool)
                if isNonPermalinkLinkedInFeed,
                   let directLinkedInStream = effectiveStreams.first(where: { LinkedInFallbackResolver.isLinkedInCDNStream($0) }) {
                    self.appendLog(level: .info, message: "Using captured direct LinkedIn CDN stream: \(directLinkedInStream)")
                    result = try await self.runDownloadWithCookieFallback(
                        targetURL: directLinkedInStream,
                        preset: preset,
                        requestedBrowser: requestedBrowser,
                        requestedBrowserLabel: requestedBrowserLabel,
                        cookiesFilePath: requestedCookiesFile,
                        outputDir: outputDir,
                        referer: "https://www.linkedin.com/",
                        userAgent: userAgent,
                        pageTitleOverride: resolvedTitleOverride,
                        customization: activeCustomization,
                        ytDlpPath: ytDlpPath,
                        ffmpegLocation: ffmpegLocation,
                        environment: env
                    )
                } else {
                    result = try await self.runDownloadWithCookieFallback(
                        targetURL: normalized,
                        preset: preset,
                        requestedBrowser: requestedBrowser,
                        requestedBrowserLabel: requestedBrowserLabel,
                        cookiesFilePath: requestedCookiesFile,
                        outputDir: outputDir,
                        referer: referer,
                        userAgent: userAgent,
                        pageTitleOverride: resolvedTitleOverride,
                        customization: activeCustomization,
                        ytDlpPath: ytDlpPath,
                        ffmpegLocation: ffmpegLocation,
                        environment: env
                    )
                }
                if result.cancelled { return }

                if result.exitCode != 0 && LinkedInFallbackResolver.isLinkedInURL(normalized) {
                    self.appendLog(level: .info, message: "Resolving direct LinkedIn media stream…")
                    self.progress = DownloadProgress(
                        fraction: 0.05,
                        percentText: "5%",
                        speedText: "--",
                        etaText: "--",
                        sizeText: "",
                        stageText: "Resolving LinkedIn stream…",
                        isIndeterminate: true
                    )
                    if let liResolved = await LinkedInFallbackResolver.resolve(
                        urlString: normalized,
                        cookiesFilePath: requestedCookiesFile,
                        referer: referer ?? normalized,
                        userAgent: userAgent
                    ) {
                        for stream in liResolved.allStreamURLs.reversed() where !effectiveStreams.contains(stream) {
                            effectiveStreams.insert(stream, at: 0)
                        }
                        resolvedTitleOverride = resolvedTitleOverride ?? liResolved.title
                        if self.metadata == nil {
                            let synMeta = LinkedInFallbackResolver.syntheticMetadata(from: liResolved)
                            self.metadata = synMeta
                            self.loadThumbnail(from: synMeta.thumbnailURL)
                        }
                    }
                }

                if result.exitCode != 0 &&
                    (YTDLPParser.isExtractorFallbackEligibleError(self.activeDownloadLines) || LinkedInFallbackResolver.isLinkedInURL(normalized)) {
                    for streamURL in effectiveStreams.prefix(3) where streamURL != normalized {
                        self.appendLog(level: .info, message: "Switching to direct stream: \(streamURL)")
                        self.capturedOutputPath = nil
                        self.activeDownloadLines.removeAll()
                        self.streamIndex = 0
                        self.highestOverallFraction = 0
                        self.lastProgressUpdateTime = 0
                        self.lastLoggedMilestone = -1
                        self.progress = DownloadProgress(
                            fraction: 0,
                            percentText: "0%",
                            speedText: "--",
                            etaText: "--",
                            sizeText: "",
                            stageText: "Downloading direct stream…",
                            isIndeterminate: true
                        )

                        result = try await self.runDownloadWithCookieFallback(
                            targetURL: streamURL,
                            preset: preset,
                            requestedBrowser: requestedBrowser,
                            requestedBrowserLabel: requestedBrowserLabel,
                            cookiesFilePath: requestedCookiesFile,
                            outputDir: outputDir,
                            referer: LinkedInFallbackResolver.isLinkedInURL(normalized) ? "https://www.linkedin.com/" : (referer ?? normalized),
                            userAgent: userAgent,
                            pageTitleOverride: resolvedTitleOverride,
                            customization: activeCustomization,
                            ytDlpPath: ytDlpPath,
                            ffmpegLocation: ffmpegLocation,
                            environment: env
                        )
                        if result.cancelled { return }
                        if result.exitCode == 0 { break }
                    }
                }

                if result.exitCode == 0 {
                    let finalPath = self.resolveFinalOutputPath()
                    if activeCustomization.alsoSaveThumbnail {
                        self.relocateCompanionThumbnailIfNeeded(near: finalPath, fallbackOutputDir: outputDir)
                    }
                    self.progress.fraction = 1.0
                    self.progress.percentText = "100%"
                    self.progress.etaText = "00:00"
                    self.progress.isIndeterminate = false
                    self.progress.stageText = "Saved to \(routeLabel)"
                    self.stage = .completed(outputPath: finalPath)
                    self.recordHistoryItem(
                        title: self.metadata?.title ?? resolvedTitleOverride ?? titleSnapshot,
                        url: normalized,
                        outputPath: finalPath,
                        presetLabel: preset.shortLabel,
                        platform: self.metadata?.platform ?? platformSnapshot,
                        routingLabel: routeLabel
                    )
                    self.triggerCompletionFeedback()
                    if let finalPath {
                        self.appendLog(level: .info, message: "Saved to \(routeLabel): \(finalPath)")
                    }
                } else {
                    let message = YTDLPParser.friendlyErrorMessage(
                        from: self.activeDownloadLines,
                        exitCode: result.exitCode,
                        requestedBrowserName: requestedBrowserLabel,
                        usedDirectFallback: result.usedDirectFallback
                    )
                    self.progress.isIndeterminate = false
                    self.progress.stageText = "Failed"
                    self.stage = .failed(message: message)
                }

                self.processNextQueuedGrabIfNeeded()
            } catch is CancellationError {
                self.stage = .cancelled
                self.progress.isIndeterminate = false
                self.progress.stageText = "Cancelled"
            } catch {
                self.progress.isIndeterminate = false
                self.stage = .failed(message: error.localizedDescription)
                self.appendLog(level: .error, message: error.localizedDescription)
                self.processNextQueuedGrabIfNeeded()
            }
        }
    }

    private func relocateCompanionThumbnailIfNeeded(near videoPath: String?, fallbackOutputDir: String) {
        let thumbTargetDir = folderRouting.resolvedThumbnailDirectory(fallbackVideoPath: fallbackOutputDir)
        guard let videoPath else { return }
        let thumbFolder = URL(fileURLWithPath: thumbTargetDir, isDirectory: true)
        let videoURL = URL(fileURLWithPath: videoPath)
        let baseName = videoURL.deletingPathExtension().lastPathComponent
        let parentDir = videoURL.deletingLastPathComponent()
        let jpgCandidate = parentDir.appendingPathComponent(baseName + ".jpg")
        let jpegCandidate = parentDir.appendingPathComponent(baseName + ".jpeg")
        let currentThumb = FileManager.default.fileExists(atPath: jpgCandidate.path) ? jpgCandidate : jpegCandidate
        guard FileManager.default.fileExists(atPath: currentThumb.path),
              currentThumb.deletingLastPathComponent().standardizedFileURL != thumbFolder.standardizedFileURL else {
            return
        }
        try? FileManager.default.createDirectory(at: thumbFolder, withIntermediateDirectories: true)
        let dest = thumbFolder.appendingPathComponent(baseName + ".jpg")
        try? FileManager.default.removeItem(at: dest)
        try? FileManager.default.moveItem(at: currentThumb, to: dest)
    }

    private func runDownloadWithCookieFallback(
        targetURL: String,
        preset: FormatPreset,
        requestedBrowser: CookieBrowser,
        requestedBrowserLabel: String,
        cookiesFilePath: String?,
        outputDir: String,
        referer: String?,
        userAgent: String?,
        pageTitleOverride: String?,
        customization: DownloadCustomization,
        ytDlpPath: String,
        ffmpegLocation: String,
        environment: [String: String]
    ) async throws -> (exitCode: Int32, usedDirectFallback: Bool, cancelled: Bool) {
        var usedDirectFallback = false

        var exitCode = try await executeDownloadPass(
            url: targetURL,
            preset: preset,
            cookies: requestedBrowser,
            cookiesFilePath: cookiesFilePath,
            outputDirectory: outputDir,
            ffmpegLocation: ffmpegLocation,
            referer: referer,
            userAgent: userAgent,
            pageTitleOverride: pageTitleOverride,
            customization: customization,
            ytDlpPath: ytDlpPath,
            environment: environment
        )

        if let handle = activeDownloadHandle, handle.isCancelled || Task.isCancelled {
            stage = .cancelled
            progress.isIndeterminate = false
            progress.stageText = "Cancelled"
            appendLog(level: .warning, message: "Download cancelled by user.")
            return (exitCode, usedDirectFallback, true)
        }

        let canRetryWithoutCookies = requestedBrowser != .none && requestedBrowser != .cookiesFile
        if exitCode != 0 && canRetryWithoutCookies && YTDLPParser.isLocalCookieAccessError(activeDownloadLines) {
            failedLocalCookieBrowsers[requestedBrowser] = Date()
            appendLog(
                level: .warning,
                message: "\(requestedBrowserLabel) cookies unavailable locally — retrying download directly without cookies…"
            )
            usedDirectFallback = true
            cookieFallbackNotice = "\(requestedBrowserLabel) cookies blocked/missing — ran without cookies"
            capturedOutputPath = nil
            activeDownloadLines.removeAll()
            streamIndex = 0
            highestOverallFraction = 0
            lastProgressUpdateTime = 0
            lastLoggedMilestone = -1
            progress = DownloadProgress(
                fraction: 0,
                percentText: "0%",
                speedText: "--",
                etaText: "--",
                sizeText: "",
                stageText: "Retrying without cookies…",
                isIndeterminate: true
            )

            exitCode = try await executeDownloadPass(
                url: targetURL,
                preset: preset,
                cookies: .none,
                cookiesFilePath: nil,
                outputDirectory: outputDir,
                ffmpegLocation: ffmpegLocation,
                referer: referer,
                userAgent: userAgent,
                pageTitleOverride: pageTitleOverride,
                customization: customization,
                ytDlpPath: ytDlpPath,
                environment: environment
            )

            if let handle = activeDownloadHandle, handle.isCancelled || Task.isCancelled {
                stage = .cancelled
                progress.isIndeterminate = false
                progress.stageText = "Cancelled"
                appendLog(level: .warning, message: "Download cancelled by user.")
                return (exitCode, usedDirectFallback, true)
            }
        }

        return (exitCode, usedDirectFallback, false)
    }

    private func executeDownloadPass(
        url: String,
        preset: FormatPreset,
        cookies: CookieBrowser,
        cookiesFilePath: String?,
        outputDirectory: String,
        ffmpegLocation: String,
        referer: String?,
        userAgent: String?,
        pageTitleOverride: String?,
        customization: DownloadCustomization,
        ytDlpPath: String,
        environment: [String: String]
    ) async throws -> Int32 {
        let args = YTDLPParser.buildDownloadArguments(
            url: url,
            preset: preset,
            cookies: cookies,
            cookiesFilePath: cookiesFilePath,
            outputDirectory: outputDirectory,
            ffmpegLocation: ffmpegLocation,
            referer: referer,
            userAgent: userAgent,
            pageTitleOverride: pageTitleOverride,
            customization: customization
        )
        appendLog(level: .command, message: "$ " + YTDLPParser.shellCommandPreview(executable: ytDlpPath, arguments: args))

        let handle = ActiveProcessHandle()
        activeDownloadHandle = handle

        let exitCode = try await ProcessRunner.runStreaming(
            executable: ytDlpPath,
            arguments: args,
            environment: environment,
            handle: handle
        ) { [weak self] line in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.activeDownloadLines.append(line)
                self.handleDownloadOutputLine(line, preset: preset)
            }
        }

        try? await Task.sleep(for: .milliseconds(60))
        return exitCode
    }

    public func cancelDownload() {
        activeDownloadHandle?.cancel()
        activeDownloadTask?.cancel()
    }

    public func chooseOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Default Folder"
        panel.message = "Choose your fallback download folder."

        if FileManager.default.fileExists(atPath: folderRouting.defaultFolder) {
            panel.directoryURL = URL(fileURLWithPath: folderRouting.defaultFolder)
        }

        if panel.runModal() == .OK, let selectedURL = panel.url {
            folderRouting.defaultFolder = selectedURL.path
        }
    }

    public func chooseFolder(for category: FolderRoutingCategory) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select \(category.shortTag)"
        panel.message = "Choose dedicated save folder for \(category.label)."

        let current = folderRouting.customPath(for: category)
        let startPath = !current.isEmpty ? current : folderRouting.defaultFolder
        if FileManager.default.fileExists(atPath: startPath) {
            panel.directoryURL = URL(fileURLWithPath: startPath)
        }

        if panel.runModal() == .OK, let selectedURL = panel.url {
            folderRouting.setCustomPath(selectedURL.path, for: category)
        }
    }

    public func resetFolder(for category: FolderRoutingCategory) {
        folderRouting.setCustomPath("", for: category)
    }

    public func openFolder(for category: FolderRoutingCategory) {
        let custom = folderRouting.customPath(for: category)
        let target = custom.isEmpty ? folderRouting.defaultFolder : custom
        try? FileManager.default.createDirectory(atPath: target, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: target))
    }

    public func setupOrganizedFolders() {
        let baseURL = URL(fileURLWithPath: Self.defaultDownloadsPath(), isDirectory: true)
            .appendingPathComponent("RM Connect", isDirectory: true)
        folderRouting.smartRoutingEnabled = true
        folderRouting.defaultFolder = baseURL.path
        for cat in FolderRoutingCategory.allCases {
            let sub = baseURL.appendingPathComponent(cat.subfolderName, isDirectory: true)
            try? FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
            folderRouting.setCustomPath(sub.path, for: cat)
        }
        appendLog(level: .info, message: "Configured smart folders under \(baseURL.path)")
    }

    public func setupOrganizedIZZFolders() {
        setupOrganizedFolders()
    }

    public func openOutputFolder() {
        if case .completed(let path) = stage,
           let path,
           FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
            return
        }
        let target = activeOutputFolderPath
        try? FileManager.default.createDirectory(atPath: target, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: target))
    }

    public func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    public func startBrowserBridge(port: UInt16 = LocalBridgeServer.defaultPort) {
        bridgeServer?.stop()
        bridgeErrorMessage = nil

        let server = LocalBridgeServer(
            port: port,
            healthProvider: { [weak self] in
                await MainActor.run {
                    guard let self else {
                        return BridgeHealthResponse(
                            ok: false,
                            port: Int(port),
                            stage: "unavailable",
                            percent: 0,
                            activeURL: nil,
                            queueCount: 0,
                            ytDlpAvailable: false,
                            ffmpegAvailable: false
                        )
                    }
                    return self.currentBridgeHealth()
                }
            },
            grabHandler: { [weak self] request in
                await MainActor.run {
                    guard let self else {
                        return BridgeGrabResponse(
                            ok: false,
                            accepted: false,
                            queued: false,
                            queuePosition: 0,
                            url: request.url,
                            preset: (request.preset ?? .bestMP4).rawValue,
                            cookiesSynced: 0,
                            message: "RM Connect service unavailable."
                        )
                    }
                    return self.handleIncomingBrowserGrab(request)
                }
            },
            queueActionHandler: { [weak self] req in
                await MainActor.run {
                    guard let self else {
                        return BridgeHealthResponse(ok: false, port: Int(port), stage: "unavailable", percent: 0, activeURL: nil, queueCount: 0, ytDlpAvailable: false, ffmpegAvailable: false)
                    }
                    return self.handleQueueBridgeAction(req)
                }
            },
            batchGrabHandler: { [weak self] req in
                await MainActor.run {
                    guard let self else {
                        return BridgeBatchGrabResponse(ok: false, addedCount: 0, queueCount: 0, message: "Service unavailable")
                    }
                    return self.handleBatchBridgeGrab(req)
                }
            }
        )
        bridgeServer = server

        Task { [weak self] in
            do {
                let bound = try await server.start()
                guard let self else { return }
                self.bridgePort = bound
                self.isBridgeListening = true
                self.bridgeErrorMessage = nil
                self.appendLog(level: .info, message: "Browser bridge listening on 127.0.0.1:\(bound)")
            } catch {
                guard let self else { return }
                self.isBridgeListening = false
                self.bridgeErrorMessage = error.localizedDescription
                self.appendLog(level: .warning, message: "Browser bridge unavailable: \(error.localizedDescription)")
            }
        }
    }

    public func stopBrowserBridge() {
        bridgeServer?.stop()
        bridgeServer = nil
        isBridgeListening = false
    }

    public func currentBridgeHealth() -> BridgeHealthResponse {
        let stageString: String
        switch stage {
        case .idle: stageString = "idle"
        case .downloading: stageString = "downloading"
        case .completed: stageString = "completed"
        case .cancelled: stageString = "cancelled"
        case .failed: stageString = "failed"
        }
        let items = downloadQueue.prefix(12).map { item in
            BridgeQueueItemSummary(
                id: item.id.uuidString,
                title: item.pageTitle ?? item.url,
                preset: item.preset.shortLabel,
                platform: item.platform,
                thumbnailURL: item.thumbnailURL
            )
        }
        return BridgeHealthResponse(
            ok: true,
            app: "RM Connect",
            version: "3.2.0",
            port: Int(bridgePort),
            stage: stageString,
            percent: progress.fraction * 100.0,
            activeURL: urlInput.isEmpty ? nil : urlInput,
            activeTitle: metadata?.title ?? requestPageTitle,
            activeThumbnailURL: metadata?.thumbnailURL?.absoluteString ?? QueuedGrabRequest.quickThumbnailURL(for: urlInput),
            speedText: stage.isActive ? progress.speedText : nil,
            etaText: stage.isActive ? progress.etaText : nil,
            queueCount: downloadQueue.count,
            queueItems: items,
            ytDlpAvailable: toolPaths.ytDlpAvailable,
            ffmpegAvailable: toolPaths.ffmpegAvailable
        )
    }

    public func handleQueueBridgeAction(_ req: BridgeQueueActionRequest) -> BridgeHealthResponse {
        switch req.action.lowercased() {
        case "moveup":
            if let idStr = req.id, let uuid = UUID(uuidString: idStr) {
                moveQueuedItemUp(id: uuid)
            }
        case "remove":
            if let idStr = req.id, let uuid = UUID(uuidString: idStr) {
                removeQueuedItem(id: uuid)
            }
        case "clear":
            clearQueue()
        case "startnext":
            startNextQueuedItemNow()
        case "cancelactive":
            cancelDownload()
        default:
            break
        }
        return currentBridgeHealth()
    }

    public func handleBatchBridgeGrab(_ req: BridgeBatchGrabRequest) -> BridgeBatchGrabResponse {
        let joined = req.urls.joined(separator: "\n")
        let source = req.browserName ?? req.source ?? "Chrome Batch"
        let added = enqueueBatchURLs(joined, preset: req.preset ?? selectedPreset, sourceLabel: source)
        return BridgeBatchGrabResponse(
            ok: true,
            addedCount: added,
            queueCount: downloadQueue.count,
            message: added > 0 ? "Added \(added) link(s) to Up Next Queue." : "No new valid links found."
        )
    }

    @discardableResult
    public func handleDeepLink(_ deepLinkURL: URL) -> Bool {
        guard let request = RMDeepLink.parse(deepLinkURL) else {
            return false
        }
        let now = Date()
        if lastDeepLinkURL == deepLinkURL.absoluteString,
           let lastAt = lastDeepLinkAt,
           now.timeIntervalSince(lastAt) < 0.6 {
            return true
        }
        lastDeepLinkURL = deepLinkURL.absoluteString
        lastDeepLinkAt = now
        _ = handleIncomingBrowserGrab(request)
        return true
    }

    @discardableResult
    public func handleIncomingBrowserGrab(_ request: BrowserGrabRequest) -> BridgeGrabResponse {
        let normalized = YTDLPParser.normalizedURLString(request.url)
        let targetPreset = request.preset ?? selectedPreset
        let requestedAction = request.resolvedAction

        guard YTDLPParser.isValidSupportedURL(normalized) else {
            return BridgeGrabResponse(
                ok: false,
                accepted: false,
                queued: false,
                queuePosition: 0,
                url: normalized,
                preset: targetPreset.rawValue,
                action: requestedAction.rawValue,
                cookiesSynced: 0,
                message: "Unsupported or invalid HTTP/HTTPS URL."
            )
        }

        bridgeRequestsCount += 1
        let sourceLabel = request.browserName ?? request.source ?? "Browser"
        let (syncedCookiePath, syncedCount) = persistExtensionCookies(request.cookies)

        if autoBringToFrontOnGrab {
            onActivateWindowRequest?()
        }

        if requestedAction == .thumbnail {
            grabThumbnailSilently(
                targetURL: normalized,
                cookiesPath: syncedCookiePath,
                referer: request.referer,
                userAgent: request.userAgent,
                pageTitle: request.pageTitle,
                sourceLabel: sourceLabel
            )
            return BridgeGrabResponse(
                ok: true,
                accepted: true,
                queued: false,
                queuePosition: 0,
                url: normalized,
                preset: targetPreset.rawValue,
                action: BrowserGrabAction.thumbnail.rawValue,
                cookiesSynced: syncedCount,
                message: "Saving Thumbnail JPG in RM Connect."
            )
        }

        let safeFallbacks = (request.fallbackStreams ?? [])
            .map(YTDLPParser.normalizedURLString)
            .filter { YTDLPParser.isValidSupportedURL($0) && $0 != normalized }

        if stage.isActive {
            let queuedItem = QueuedGrabRequest(
                url: normalized,
                preset: targetPreset,
                sourceLabel: sourceLabel,
                extensionCookiesPath: syncedCookiePath,
                extensionCookieCount: syncedCount,
                extensionBrowserName: request.browserName,
                referer: request.referer,
                userAgent: request.userAgent,
                pageTitle: request.pageTitle,
                fallbackStreams: safeFallbacks
            )
            let position = enqueuePreparedItem(queuedItem)
            appendLog(
                level: .info,
                message: "Queued (#\(position)) from \(sourceLabel) [\(targetPreset.shortLabel)]: \(normalized)"
            )
            return BridgeGrabResponse(
                ok: true,
                accepted: true,
                queued: true,
                queuePosition: position,
                url: normalized,
                preset: targetPreset.rawValue,
                action: requestedAction.rawValue,
                cookiesSynced: syncedCount,
                message: "Queued in RM Connect (#\(position))."
            )
        }

        let shouldStart = requestedAction == .download
        applyIncomingRequest(
            url: normalized,
            preset: targetPreset,
            extensionCookiesPath: syncedCookiePath,
            cookieCount: syncedCount,
            browserName: request.browserName,
            sourceLabel: sourceLabel,
            referer: request.referer,
            userAgent: request.userAgent,
            pageTitle: request.pageTitle,
            fallbackStreams: safeFallbacks,
            autoStart: shouldStart
        )

        return BridgeGrabResponse(
            ok: true,
            accepted: true,
            queued: false,
            queuePosition: 0,
            url: normalized,
            preset: targetPreset.rawValue,
            action: requestedAction.rawValue,
            cookiesSynced: syncedCount,
            message: shouldStart ? "Downloading in RM Connect Menu Bar." : "Preview loaded in RM Connect."
        )
    }

    public func removeQueuedItem(id: UUID) {
        downloadQueue.removeAll { $0.id == id }
        queueThumbnails.removeValue(forKey: id)
    }

    public func moveQueuedItemUp(id: UUID) {
        guard let idx = downloadQueue.firstIndex(where: { $0.id == id }), idx > 0 else { return }
        downloadQueue.swapAt(idx, idx - 1)
    }

    public func clearQueue() {
        downloadQueue.removeAll()
        queueThumbnails.removeAll()
    }

    public func startNextQueuedItemNow() {
        guard !stage.isActive else { return }
        processNextQueuedGrabIfNeeded()
    }

    @discardableResult
    public func enqueuePreparedItem(_ item: QueuedGrabRequest) -> Int {
        downloadQueue.append(item)
        if let thumbStr = item.thumbnailURL, let thumbURL = URL(string: thumbStr) {
            loadQueueThumbnail(for: item.id, url: thumbURL)
        }
        if item.cachedMetadata == nil {
            prefetchMetadataForQueuedItem(item)
        }
        return downloadQueue.count
    }

    private func loadQueueThumbnail(for id: UUID, url: URL) {
        Task { [weak self] in
            var req = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 12)
            req.setValue(
                "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Safari/605.1.15",
                forHTTPHeaderField: "User-Agent"
            )
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  (resp as? HTTPURLResponse).map({ (200...299).contains($0.statusCode) }) ?? true,
                  let img = NSImage(data: data) else {
                return
            }
            guard let self, self.downloadQueue.contains(where: { $0.id == id }) else { return }
            self.queueThumbnails[id] = img
        }
    }

    private func prefetchMetadataForQueuedItem(_ item: QueuedGrabRequest) {
        guard toolPaths.ytDlpAvailable else { return }
        let ytDlpPath = toolPaths.ytDlpPath
        let ffmpegLocation = toolPaths.ffmpegDirectoryPath
        let env = YTDLPParser.buildEnvironment(additionalBinDirectory: toolPaths.bundledBinDirectory)
        let cookieSettings = effectiveCookieSettings()
        let activeCookies = item.extensionCookiesPath.map { (CookieBrowser.cookiesFile, Optional($0)) }
            ?? (cookieSettings.browser, cookieSettings.filePath)

        Task { [weak self] in
            var args = YTDLPParser.buildInfoArguments(
                url: item.url,
                cookies: activeCookies.0,
                cookiesFilePath: activeCookies.1,
                ffmpegLocation: ffmpegLocation,
                referer: item.referer,
                userAgent: item.userAgent
            )
            var res = try? await ProcessRunner.runBuffered(
                executable: ytDlpPath,
                arguments: args,
                environment: env,
                handle: ActiveProcessHandle()
            )
            if let r = res, r.exitCode != 0,
               activeCookies.0 != .none, activeCookies.0 != .cookiesFile {
                args = YTDLPParser.buildInfoArguments(
                    url: item.url,
                    cookies: .none,
                    cookiesFilePath: nil,
                    ffmpegLocation: ffmpegLocation,
                    referer: item.referer,
                    userAgent: item.userAgent
                )
                res = try? await ProcessRunner.runBuffered(
                    executable: ytDlpPath,
                    arguments: args,
                    environment: env,
                    handle: ActiveProcessHandle()
                )
            }
            guard let r = res, r.exitCode == 0,
                  let parsed = try? YTDLPParser.parseMetadata(from: r.stdoutData) else {
                return
            }
            guard let self, let idx = self.downloadQueue.firstIndex(where: { $0.id == item.id }) else { return }
            self.downloadQueue[idx].cachedMetadata = parsed
            self.downloadQueue[idx].pageTitle = parsed.title
            self.downloadQueue[idx].platform = parsed.platform
            if let thumb = parsed.thumbnailURL {
                self.downloadQueue[idx].thumbnailURL = thumb.absoluteString
                if self.queueThumbnails[item.id] == nil {
                    self.loadQueueThumbnail(for: item.id, url: thumb)
                }
            }
        }
    }

    public func revealHistoryItem(_ item: DownloadHistoryItem) {
        if let path = item.outputPath, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            urlInput = item.url
            fetchInfo(force: true)
        }
    }

    public func clearHistory() {
        downloadHistory.removeAll()
        persistHistory()
    }

    public func refreshYtDlpVersion() {
        guard toolPaths.ytDlpAvailable else { return }
        let path = toolPaths.ytDlpPath
        let env = YTDLPParser.buildEnvironment(additionalBinDirectory: toolPaths.bundledBinDirectory)
        Task { [weak self] in
            let res = try? await ProcessRunner.runBuffered(
                executable: path,
                arguments: ["--version"],
                environment: env,
                handle: ActiveProcessHandle()
            )
            if let data = res?.stdoutData,
               let version = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !version.isEmpty {
                self?.ytDlpVersionText = version
            }
        }
    }

    public func updateYtDlpEngine() {
        guard toolPaths.ytDlpAvailable, !isUpdatingYtDlp else { return }
        isUpdatingYtDlp = true
        let sourcePath = toolPaths.ytDlpPath
        let env = YTDLPParser.buildEnvironment(additionalBinDirectory: toolPaths.bundledBinDirectory)

        Task { [weak self] in
            guard let self else { return }
            defer {
                self.isUpdatingYtDlp = false
                self.refreshYtDlpVersion()
            }

            // Never mutate a signed .app bundle binary directly — copy to Application Support/RM Connect/bin first
            var targetExecutable = sourcePath
            if sourcePath.contains(".app/Contents/Resources/"),
               let userBinDir = ToolPaths.userManagedBinDirectory() {
                let fm = FileManager.default
                let userYtDlp = URL(fileURLWithPath: userBinDir, isDirectory: true).appendingPathComponent("yt-dlp").path
                do {
                    try fm.createDirectory(atPath: userBinDir, withIntermediateDirectories: true)
                    if !fm.isExecutableFile(atPath: userYtDlp) {
                        if fm.fileExists(atPath: userYtDlp) {
                            try fm.removeItem(atPath: userYtDlp)
                        }
                        try fm.copyItem(atPath: sourcePath, toPath: userYtDlp)
                        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: userYtDlp)
                    }
                    targetExecutable = userYtDlp
                } catch {
                    self.appendLog(level: .warning, message: "Could not prepare user-writable yt-dlp copy: \(error.localizedDescription)")
                }
            }

            let res = try? await ProcessRunner.runBuffered(
                executable: targetExecutable,
                arguments: ["-U"],
                environment: env,
                handle: ActiveProcessHandle()
            )
            if let out = res.flatMap({ String(data: $0.stdoutData, encoding: .utf8) })?.trimmingCharacters(in: .whitespacesAndNewlines),
               !out.isEmpty {
                self.appendLog(level: .info, message: out)
            }
        }
    }

    private func applyIncomingRequest(
        url: String,
        preset: FormatPreset,
        extensionCookiesPath cookiePath: String?,
        cookieCount: Int,
        browserName: String?,
        sourceLabel: String,
        referer: String?,
        userAgent: String?,
        pageTitle: String?,
        fallbackStreams: [String],
        autoStart: Bool,
        preloadedMetadata: VideoMetadata? = nil,
        preloadedThumbnail: NSImage? = nil
    ) {
        autoFetchTask?.cancel()
        activeFetchHandle?.cancel()
        activeFetchTask?.cancel()
        thumbnailTask?.cancel()

        isApplyingExtensionState = true
        defer { isApplyingExtensionState = false }

        if let preloadedMetadata {
            metadata = preloadedMetadata
            thumbnailImage = preloadedThumbnail
            if preloadedThumbnail == nil {
                loadThumbnail(from: preloadedMetadata.thumbnailURL)
            }
        } else if urlInput != url {
            metadata = nil
            thumbnailImage = nil
        }
        urlInput = url
        selectedPreset = preset
        requestReferer = YTDLPParser.sanitizeHeaderValue(referer)
        requestUserAgent = YTDLPParser.sanitizeHeaderValue(userAgent)
        requestPageTitle = pageTitle
        requestFallbackStreams = fallbackStreams
        fetchErrorMessage = nil
        cookieFallbackNotice = nil
        lastFetchedKey = nil

        if let cookiePath {
            extensionCookiesPath = cookiePath
            let label = browserName ?? "Browser Extension"
            extensionCookiesSummary = "\(label) (\(cookieCount) cookies)"
            appendLog(level: .info, message: "Synced \(cookieCount) cookies from \(label).")
        } else {
            extensionCookiesPath = nil
            extensionCookiesSummary = nil
        }

        appendLog(level: .info, message: "Connected from \(sourceLabel) [\(preset.shortLabel)]: \(url)")

        if autoStart {
            startDownload()
            // Also fetch metadata in parallel for rich title/thumbnail inside Menu Bar Popover while downloading silently!
            fetchSilentPreviewMetadataIfNeeded(url: url)
        } else {
            fetchInfo(force: true)
        }
    }

    private func fetchSilentPreviewMetadataIfNeeded(url: String) {
        guard metadata == nil, toolPaths.ytDlpAvailable else { return }
        let cookieSettings = effectiveCookieSettings()
        let ytDlpPath = toolPaths.ytDlpPath
        let ffmpegLocation = toolPaths.ffmpegDirectoryPath
        let env = YTDLPParser.buildEnvironment(additionalBinDirectory: toolPaths.bundledBinDirectory)
        let args = YTDLPParser.buildInfoArguments(
            url: url,
            cookies: cookieSettings.browser,
            cookiesFilePath: cookieSettings.filePath,
            ffmpegLocation: ffmpegLocation,
            referer: requestReferer,
            userAgent: requestUserAgent
        )
        Task { [weak self] in
            guard let res = try? await ProcessRunner.runBuffered(
                executable: ytDlpPath,
                arguments: args,
                environment: env,
                handle: ActiveProcessHandle()
            ), res.exitCode == 0,
                  let parsed = try? YTDLPParser.parseMetadata(from: res.stdoutData) else {
                return
            }
            guard let self, self.urlInput == url else { return }
            self.metadata = parsed
            self.loadThumbnail(from: parsed.thumbnailURL)
        }
    }

    private func processNextQueuedGrabIfNeeded() {
        guard !stage.isActive, !downloadQueue.isEmpty else { return }
        let next = downloadQueue.removeFirst()
        let cachedThumb = queueThumbnails.removeValue(forKey: next.id)
        applyIncomingRequest(
            url: next.url,
            preset: next.preset,
            extensionCookiesPath: next.extensionCookiesPath,
            cookieCount: next.extensionCookieCount,
            browserName: next.extensionBrowserName,
            sourceLabel: next.sourceLabel,
            referer: next.referer,
            userAgent: next.userAgent,
            pageTitle: next.pageTitle,
            fallbackStreams: next.fallbackStreams,
            autoStart: true,
            preloadedMetadata: next.cachedMetadata,
            preloadedThumbnail: cachedThumb
        )
    }

    private func persistExtensionCookies(_ cookies: [BrowserCookieItem]?) -> (path: String?, count: Int) {
        guard let cookies, !cookies.isEmpty else { return (nil, 0) }
        let dirURL = Self.appSupportDirectoryURL()
        let filename = "extension-cookies-\(UUID().uuidString.prefix(8)).txt"
        let targetURL = dirURL.appendingPathComponent(filename)
        cleanupOldExtensionCookieFiles(in: dirURL)

        do {
            let count = try NetscapeCookieWriter.write(cookies: cookies, toFileURL: targetURL)
            guard count > 0 else { return (nil, 0) }
            return (targetURL.path, count)
        } catch {
            appendLog(level: .warning, message: "Could not save synced extension cookies: \(error.localizedDescription)")
            return (nil, 0)
        }
    }

    private func cleanupOldExtensionCookieFiles(in dirURL: URL) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(
            at: dirURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: .skipsHiddenFiles
        ) else {
            return
        }
        let cutoff = Date().addingTimeInterval(-3600)
        for fileURL in files where fileURL.lastPathComponent.hasPrefix("extension-cookies-") {
            if fileURL.path == extensionCookiesPath { continue }
            let modDate = (try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if modDate < cutoff {
                try? fm.removeItem(at: fileURL)
            }
        }
    }

    public static func appSupportDirectoryURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("RM Connect", isDirectory: true)
    }

    public static func bundledBrowserExtensionDirectory() -> URL? {
        let fm = FileManager.default
        if let resourceURL = Bundle.main.resourceURL {
            let bundled = resourceURL.appendingPathComponent("BrowserExtension", isDirectory: true)
            if fm.fileExists(atPath: bundled.appendingPathComponent("manifest.json").path) {
                return bundled
            }
        }
        let devFolder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("browser-extension", isDirectory: true)
        if fm.fileExists(atPath: devFolder.appendingPathComponent("manifest.json").path) {
            return devFolder
        }
        return nil
    }

    public static func installedExtensionDirectoryURL() -> URL {
        appSupportDirectoryURL().appendingPathComponent("RMConnect-BrowserExtension", isDirectory: true)
    }

    @discardableResult
    public func installAndRevealBrowserExtension() -> String? {
        guard let sourceDir = Self.bundledBrowserExtensionDirectory() else {
            appendLog(level: .warning, message: "Bundled browser extension files were not found.")
            return nil
        }

        let targetDir = Self.installedExtensionDirectoryURL()
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: targetDir.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: targetDir.path) {
                try fm.removeItem(at: targetDir)
            }
            try fm.copyItem(at: sourceDir, to: targetDir)

            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(targetDir.path, forType: .string)
            NSWorkspace.shared.activateFileViewerSelecting([targetDir])
            appendLog(level: .info, message: "Prepared browser extension folder at \(targetDir.path)")
            return targetDir.path
        } catch {
            appendLog(level: .error, message: "Failed to prepare extension folder: \(error.localizedDescription)")
            return nil
        }
    }

    public func copyBookmarkletToClipboard() {
        let snippet = "javascript:(function(){location.href='rmconnect://grab?url='+encodeURIComponent(location.href)+'&autostart=1&source=bookmarklet';})();"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(snippet, forType: .string)
        appendLog(level: .info, message: "Copied universal RM Connect bookmarklet to clipboard.")
    }

    public func clearLogs() {
        logs.removeAll()
    }

    public func copyLogsToClipboard() {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let text = logs.map { "[\(formatter.string(from: $0.timestamp))] \($0.message)" }.joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func persistFolderRouting() {
        if let data = try? JSONEncoder().encode(folderRouting) {
            defaults.set(data, forKey: DefaultsKey.folderRoutingJSON)
        }
    }

    private func persistCustomization() {
        if let data = try? JSONEncoder().encode(customization) {
            defaults.set(data, forKey: DefaultsKey.customizationJSON)
        }
    }

    private static func historyFileURL() -> URL {
        appSupportDirectoryURL().appendingPathComponent("history.json")
    }

    private func loadDownloadHistory() {
        let url = Self.historyFileURL()
        guard let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([DownloadHistoryItem].self, from: data) else {
            return
        }
        downloadHistory = items
    }

    private func recordHistoryItem(
        title: String,
        url: String,
        outputPath: String?,
        presetLabel: String,
        platform: String,
        routingLabel: String
    ) {
        let item = DownloadHistoryItem(
            title: title,
            url: url,
            outputPath: outputPath,
            presetLabel: presetLabel,
            platform: platform,
            routingLabel: routingLabel
        )
        downloadHistory.insert(item, at: 0)
        if downloadHistory.count > 50 {
            downloadHistory = Array(downloadHistory.prefix(50))
        }
        persistHistory()
    }

    private func persistHistory() {
        let url = Self.historyFileURL()
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(downloadHistory) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func updateClipboardMonitorState() {
        clipboardTask?.cancel()
        guard autoMonitorClipboard else { return }
        lastObservedPasteboardCount = NSPasteboard.general.changeCount
        clipboardTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(800))
                guard !Task.isCancelled, let self else { return }
                let count = NSPasteboard.general.changeCount
                if count != self.lastObservedPasteboardCount {
                    self.lastObservedPasteboardCount = count
                    if !self.stage.isActive,
                       let clip = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
                       clip != self.urlInput,
                       YTDLPParser.isValidSupportedURL(clip),
                       Self.looksLikeMediaHost(clip) {
                        self.urlInput = clip
                        self.fetchInfo(force: true)
                    }
                }
            }
        }
    }

    private static func looksLikeMediaHost(_ urlString: String) -> Bool {
        let lower = urlString.lowercased()
        return ["youtube.com", "youtu.be", "instagram.com", "tiktok.com", "facebook.com", "fb.watch", "x.com", "twitter.com", "vimeo.com", "reddit.com", ".m3u8", ".mp4", ".mpd"].contains { lower.contains($0) }
    }

    private static func parseStderrLines(from data: Data) -> [String] {
        (String(data: data, encoding: .utf8) ?? "")
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func logStderrLines(_ lines: [String]) {
        for line in lines {
            let level: LogLevel = line.contains("ERROR:") ? .error : (line.contains("WARNING:") ? .warning : .info)
            appendLog(level: level, message: line)
        }
    }

    private func handleDownloadOutputLine(_ rawLine: String, preset: FormatPreset) {
        let event = YTDLPParser.parseLine(rawLine)
        switch event {
        case .outputFilePath(let path):
            capturedOutputPath = path
        case .streamDestination(let path, let isAudioHint):
            streamIndex += 1
            lastLoggedMilestone = -1
            capturedOutputPath = path
            if preset.isAudioOnly || isAudioHint {
                currentStreamLabel = streamIndex > 1 ? "Downloading Audio (2/2)…" : "Downloading Audio…"
            } else {
                currentStreamLabel = streamIndex == 1 ? "Downloading Video (1/2)…" : "Downloading Audio (2/2)…"
            }
            progress.stageText = currentStreamLabel
            appendLog(level: .info, message: rawLine)
        case .progress(let percent, let size, let speed, let eta):
            let streamFraction = min(max(percent, 0), 100) / 100.0
            let mappedFraction: Double
            if activeDownloadPresetIsAudioOnly || (!activeDownloadExpectsDualStreams && streamIndex <= 1) {
                mappedFraction = 0.02 + streamFraction * 0.94
            } else if streamIndex <= 1 {
                mappedFraction = 0.02 + streamFraction * 0.70
            } else {
                mappedFraction = 0.72 + streamFraction * 0.24
            }

            let overall = min(0.98, max(highestOverallFraction, mappedFraction))
            let now = CFAbsoluteTimeGetCurrent()
            let shouldPublish = now - lastProgressUpdateTime >= 0.09
                || overall - highestOverallFraction >= 0.015
                || percent >= 99.9
                || progress.isIndeterminate
            highestOverallFraction = overall

            if shouldPublish {
                lastProgressUpdateTime = now
                let pctDisplay = overall * 100.0
                progress = DownloadProgress(
                    fraction: overall,
                    percentText: pctDisplay >= 99.5 ? "99%" : String(format: "%.0f%%", max(1, pctDisplay)),
                    speedText: speed ?? progress.speedText,
                    etaText: eta ?? progress.etaText,
                    sizeText: size ?? progress.sizeText,
                    stageText: currentStreamLabel,
                    isIndeterminate: false
                )
            }

            let milestone = Int((percent / 25.0).rounded(.down)) * 25
            if milestone >= 25 && milestone <= 100 && milestone > lastLoggedMilestone {
                lastLoggedMilestone = milestone
                appendLog(level: .progress, message: rawLine)
            }
        case .postProcess(let stageLabel, let destinationPath):
            if let destinationPath {
                capturedOutputPath = destinationPath
            }
            highestOverallFraction = max(highestOverallFraction, 0.97)
            lastProgressUpdateTime = CFAbsoluteTimeGetCurrent()
            progress = DownloadProgress(
                fraction: 0.98,
                percentText: "99%",
                speedText: "--",
                etaText: "00:01",
                sizeText: progress.sizeText,
                stageText: stageLabel,
                isIndeterminate: true
            )
            appendLog(level: .info, message: rawLine)
        case .alreadyDownloaded(let path):
            capturedOutputPath = path
            highestOverallFraction = 1.0
            progress = DownloadProgress(
                fraction: 1.0,
                percentText: "100%",
                speedText: "--",
                etaText: "00:00",
                sizeText: progress.sizeText,
                stageText: "Already downloaded",
                isIndeterminate: false
            )
            appendLog(level: .info, message: rawLine)
        case .log(let level, let text):
            appendLog(level: level, message: text)
        }
    }

    private func resolveFinalOutputPath() -> String? {
        guard let path = capturedOutputPath, !path.isEmpty else { return nil }
        if FileManager.default.fileExists(atPath: path) {
            return path
        }
        return nil
    }

    private func appendLog(level: LogLevel, message: String) {
        if logs.count >= 250 {
            logs.removeFirst(logs.count - 200)
        }
        logs.append(LogEntry(level: level, message: message))
    }

    private func triggerCompletionFeedback() {
        justCompletedFlash = true
        completionFlashTask?.cancel()
        completionFlashTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3.0))
            guard !Task.isCancelled else { return }
            self?.justCompletedFlash = false
        }
        if manageLoginItem && playSoundOnFinish {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }
    }

    private func loadThumbnail(from url: URL?) {
        thumbnailTask?.cancel()
        thumbnailImage = nil
        guard let url else { return }

        if let cached = thumbnailCache.object(forKey: url as NSURL) {
            thumbnailImage = cached
            return
        }

        thumbnailTask = Task { [weak self] in
            var request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 15)
            request.setValue(
                "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Safari/605.1.15",
                forHTTPHeaderField: "User-Agent"
            )
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard !Task.isCancelled else { return }
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    return
                }
                if let image = NSImage(data: data) {
                    self?.thumbnailCache.setObject(image, forKey: url as NSURL)
                    self?.thumbnailImage = image
                }
            } catch {
                // Ignore transient thumbnail errors
            }
        }
    }
}
