import AppKit
import RMConnectCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var service: YTDLPService?
    var activateMainWindowAction: (() -> Void)?
    private var pendingDeepLinks: [URL] = []

    func bind(service: YTDLPService, activateMainWindow: @escaping () -> Void) {
        self.service = service
        self.activateMainWindowAction = activateMainWindow

        service.onActivateWindowRequest = { [weak self] in
            self?.bringMainWindowToFront()
        }
        service.onRunModeChanged = { [weak self] mode in
            self?.applyRunMode(mode)
        }
        applyRunMode(service.appRunMode)

        if !pendingDeepLinks.isEmpty {
            let queued = pendingDeepLinks
            pendingDeepLinks.removeAll()
            for url in queued {
                _ = service.handleDeepLink(url)
            }
            if service.autoBringToFrontOnGrab && service.appRunMode == .windowAndMenuBar {
                bringMainWindowToFront()
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        let launchedInBackground = CommandLine.arguments.contains("--background")
        let startMenuOnly = launchedInBackground || service?.appRunMode == .menuBarOnly
        NSApp.setActivationPolicy(startMenuOnly ? .accessory : .regular)

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if startMenuOnly {
                for window in NSApp.windows where window.identifier?.rawValue == "main" || window.title == "RM Connect" {
                    window.orderOut(nil)
                }
            } else {
                self.bringMainWindowToFront()
            }
        }
    }

    func applyRunMode(_ mode: AppRunMode) {
        switch mode {
        case .windowAndMenuBar:
            NSApp.setActivationPolicy(.regular)
            for window in NSApp.windows where window.identifier?.rawValue == "main" || window.title == "RM Connect" {
                Self.configure(window: window, themeMode: service?.themeMode ?? .electricGlass)
            }
        case .menuBarOnly:
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        if service?.appRunMode == .menuBarOnly {
            return false
        }
        return !(service?.keepRunningInMenuBar ?? true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        bringMainWindowToFront()
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard let scheme = url.scheme?.lowercased(), RMDeepLink.supportedSchemes.contains(scheme) else {
                continue
            }
            if let service {
                _ = service.handleDeepLink(url)
                if service.autoBringToFrontOnGrab {
                    bringMainWindowToFront()
                }
            } else {
                pendingDeepLinks.append(url)
            }
        }
    }

    func bringMainWindowToFront() {
        // Temporarily show regular policy if opening full window from Menu Bar Only mode
        if NSApp.activationPolicy() == .accessory && service?.appRunMode == .windowAndMenuBar {
            NSApp.setActivationPolicy(.regular)
        }
        activateMainWindowAction?()
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async { [weak self] in
            for window in NSApp.windows where window.identifier?.rawValue == "main" || window.title == "RM Connect" {
                Self.configure(window: window, themeMode: self?.service?.themeMode ?? .electricGlass)
                window.makeKeyAndOrderFront(nil)
            }
        }
    }

    @MainActor
    static func configure(window: NSWindow, themeMode: AppThemeMode) {
        let isGlass = themeMode != .inkBlack
        window.backgroundColor = isGlass ? .clear : NSColor(red: 8.0 / 255.0, green: 11.0 / 255.0, blue: 18.0 / 255.0, alpha: 1.0)
        window.isOpaque = !isGlass
        window.hasShadow = true
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.appearance = NSAppearance(named: .darkAqua)
    }
}

struct WindowConfigurator: NSViewRepresentable {
    let themeMode: AppThemeMode

    final class Coordinator {
        weak var lastWindow: NSWindow?
        var lastThemeMode: AppThemeMode?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                context.coordinator.lastWindow = window
                context.coordinator.lastThemeMode = themeMode
                AppDelegate.configure(window: window, themeMode: themeMode)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            guard let window = nsView.window else { return }
            if context.coordinator.lastWindow !== window || context.coordinator.lastThemeMode != themeMode {
                context.coordinator.lastWindow = window
                context.coordinator.lastThemeMode = themeMode
                AppDelegate.configure(window: window, themeMode: themeMode)
            }
        }
    }
}

@main
struct RMConnectApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var service = YTDLPService(startBrowserBridge: true)
    @StateObject private var browserSheetState = StateBox(false)
    @StateObject private var folderSheetState = StateBox(false)
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        let palette = ThemePalette.forMode(service.themeMode)

        Window("RM Connect", id: "main") {
            ContentView(
                service: service,
                isBrowserIntegrationSheetPresented: $browserSheetState.value,
                isFolderRoutingSheetPresented: $folderSheetState.value
            )
            .environment(\.palette, palette)
            .background(WindowConfigurator(themeMode: service.themeMode))
            .preferredColorScheme(.dark)
            .onAppear {
                appDelegate.bind(service: service) {
                    openWindow(id: "main")
                }
            }
            .onOpenURL { url in
                _ = service.handleDeepLink(url)
                if service.autoBringToFrontOnGrab {
                    appDelegate.bringMainWindowToFront()
                }
            }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .help) {
                Button("Browser Extension Setup…") {
                    browserSheetState.value = true
                    appDelegate.bringMainWindowToFront()
                }
                Button("Smart Folder Routing…") {
                    folderSheetState.value = true
                    appDelegate.bringMainWindowToFront()
                }
                Button("Preview Follow-for-Unlock…") {
                    service.previewWelcomeGate()
                    appDelegate.bringMainWindowToFront()
                }
                Button("@byrabbymia on Instagram") {
                    service.openCreatorInstagram()
                }
            }
            CommandMenu("Actions") {
                Button("Paste & Fetch Link") {
                    service.pasteFromClipboardAndFetch()
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                Button("Fetch Video Info") {
                    service.fetchInfo(force: true)
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(!service.canFetchInfo)

                Button("Start Download") {
                    service.startDownload()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!service.canStartDownload)

                Button("Download Thumbnail") {
                    service.downloadCurrentThumbnail()
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(!service.canDownloadThumbnail)

                Divider()

                Button("Browser Extension Setup…") {
                    browserSheetState.value = true
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])

                Button("Smart Quality Folders…") {
                    folderSheetState.value = true
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button("Toggle Logs & History") {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        service.isLogDrawerOpen.toggle()
                    }
                }
                .keyboardShortcut("l", modifiers: .command)
            }
        }

        MenuBarExtra {
            MenuBarControllerView(
                service: service,
                palette: palette,
                onOpenMainWindow: {
                    appDelegate.bringMainWindowToFront()
                },
                onOpenBrowserSetup: {
                    browserSheetState.value = true
                    appDelegate.bringMainWindowToFront()
                },
                onOpenFolderRouting: {
                    folderSheetState.value = true
                    appDelegate.bringMainWindowToFront()
                }
            )
            .environment(\.palette, palette)
            .preferredColorScheme(.dark)
        } label: {
            MenuBarStatusLabel(service: service)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarStatusLabel: View {
    @ObservedObject var service: YTDLPService

    var body: some View {
        HStack(spacing: 5) {
            if let icon = BrandAssets.menuBarTemplateImage {
                Image(nsImage: icon)
            } else {
                Image(systemName: "arrow.down.to.line.circle.fill")
            }

            if service.stage.isActive {
                let speed = service.progress.speedText
                let suffix = service.downloadQueue.isEmpty ? "" : " (+\(service.downloadQueue.count))"
                Text(speed == "--" ? "\(service.progress.percentText)\(suffix)" : "\(service.progress.percentText) • \(speed)\(suffix)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .monospacedDigit()
            } else if service.justCompletedFlash {
                Text("Saved ✓")
                    .font(.system(size: 10.5, weight: .bold))
            } else if !service.downloadQueue.isEmpty {
                Text("Q:\(service.downloadQueue.count)")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
            }
        }
    }
}
