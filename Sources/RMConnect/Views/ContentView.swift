import RMConnectCore
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var service: YTDLPService
    @Binding var isBrowserIntegrationSheetPresented: Bool
    @Binding var isFolderRoutingSheetPresented: Bool
    @Environment(\.palette) private var palette
    @StateObject private var isDropTargetedBox = StateBox(false)

    var body: some View {
        VStack(spacing: 0) {
            HeaderView(
                service: service,
                onTapBrowserIntegration: { isBrowserIntegrationSheetPresented = true },
                onTapFolderRouting: { isFolderRoutingSheetPresented = true }
            )

            VStack(spacing: 11) {
                if !service.toolPaths.ytDlpAvailable || !service.toolPaths.ffmpegAvailable {
                    missingToolsBanner
                }

                URLInputCard(service: service)

                if service.metadata != nil || service.isFetchingInfo || service.fetchErrorMessage != nil {
                    VideoPreviewCard(service: service)
                        .transition(.opacity)
                }

                ControlsCard(
                    service: service,
                    onTapConfigureFolders: { isFolderRoutingSheetPresented = true }
                )

                ProgressCard(service: service)

                LogDrawerView(service: service)

                CreatorFooterBar(
                    themeLabel: service.themeMode.displayName,
                    onTapInstagram: { service.openCreatorInstagram() }
                )
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)
            .animation(.easeOut(duration: 0.16), value: service.metadata != nil)
            .animation(.easeOut(duration: 0.16), value: service.stage.isActive)
        }
        .frame(width: 656)
        .fixedSize(horizontal: false, vertical: true)
        .background(GlassWindowBackdrop(palette: palette))
        .overlay {
            if isDropTargetedBox.value {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(palette.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
                    .background(palette.accent.opacity(0.10))
                    .overlay {
                        VStack(spacing: 8) {
                            Image(systemName: "arrow.down.doc.fill")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(palette.accent)
                            Text("Drop video link(s) or cookies.txt anywhere")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                        }
                    }
                    .padding(10)
            }
        }
        .overlay {
            if service.isWelcomeGatePresented {
                FollowUnlockOverlayView(service: service)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .onDrop(of: [.url, .plainText, .fileURL], isTargeted: $isDropTargetedBox.value) { providers in
            handleWindowDrop(providers: providers)
        }
        .animation(.easeOut(duration: 0.22), value: service.isWelcomeGatePresented)
        .ignoresSafeArea(.container, edges: .top)
        .sheet(isPresented: $isBrowserIntegrationSheetPresented) {
            BrowserIntegrationSheet(service: service)
                .environment(\.palette, palette)
        }
        .sheet(isPresented: $isFolderRoutingSheetPresented) {
            FolderRoutingSheet(service: service)
                .environment(\.palette, palette)
        }
    }

    private var missingToolsBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "wrench.and.screwdriver.fill")
                .font(.system(size: 13))
                .foregroundStyle(palette.warning)
            Text(missingToolsMessage)
                .font(.system(size: 11.5))
                .foregroundStyle(palette.textPrimary)
            Spacer()
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.warning.opacity(0.14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.warning.opacity(0.35), lineWidth: 1)
        )
    }

    private var missingToolsMessage: String {
        var missing: [String] = []
        if !service.toolPaths.ytDlpAvailable { missing.append("yt-dlp") }
        if !service.toolPaths.ffmpegAvailable { missing.append("ffmpeg") }
        return "Missing required binary: \(missing.joined(separator: ", "))"
    }

    private func handleWindowDrop(providers: [NSItemProvider]) -> Bool {
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
                    guard let url = (item as? URL)
                        ?? (item as? Data).flatMap({ URL(dataRepresentation: $0, relativeTo: nil) }) else {
                        return
                    }
                    Task { @MainActor in
                        if url.pathExtension.lowercased() == "txt",
                           let content = try? String(contentsOf: url, encoding: .utf8) {
                            if content.contains("# Netscape HTTP Cookie File") || url.lastPathComponent.lowercased().contains("cookie") {
                                service.cookiesFilePath = url.path
                                service.cookieBrowser = .cookiesFile
                            } else {
                                _ = service.enqueueBatchURLs(content, sourceLabel: "Dropped .txt")
                            }
                        } else {
                            _ = service.handleDroppedText(url.absoluteString)
                        }
                    }
                }
                handled = true
            } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.url.identifier) { item, _ in
                    let raw = (item as? URL)?.absoluteString
                        ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
                    if let raw {
                        Task { @MainActor in _ = service.handleDroppedText(raw) }
                    }
                }
                handled = true
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) { item, _ in
                    let raw = (item as? String)
                        ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
                    if let raw {
                        Task { @MainActor in _ = service.handleDroppedText(raw) }
                    }
                }
                handled = true
            }
        }
        return handled
    }
}

private struct CreatorFooterBar: View {
    let themeLabel: String
    let onTapInstagram: () -> Void
    @Environment(\.palette) private var palette
    @StateObject private var hoverBox = StateBox(false)

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onTapInstagram) {
                HStack(spacing: 6) {
                    Text("by")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.textMuted)

                    HStack(spacing: 4) {
                        Image(systemName: "camera.aperture")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(hoverBox.value ? palette.accentForeground : palette.accent)
                        Text("@byrabbymia")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(hoverBox.value ? palette.accentForeground : palette.textPrimary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(hoverBox.value ? palette.accent : palette.card)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(hoverBox.value ? palette.accent : palette.border, lineWidth: 1)
                    )
                }
            }
            .buttonStyle(.plain)
            .onHover { hoverBox.value = $0 }
            .animation(.easeOut(duration: 0.14), value: hoverBox.value)
            .help("Open @byrabbymia on Instagram")

            Spacer()

            Text("RM Connect v3.2 • \(themeLabel) • Universal macOS")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(palette.textMuted)
        }
        .padding(.top, 2)
    }
}
