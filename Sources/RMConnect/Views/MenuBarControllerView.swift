import AppKit
import RMConnectCore
import SwiftUI
import UniformTypeIdentifiers

struct MenuBarControllerView: View {
    @ObservedObject var service: YTDLPService
    let palette: ThemePalette
    let onOpenMainWindow: () -> Void
    let onOpenBrowserSetup: () -> Void
    let onOpenFolderRouting: () -> Void

    // 0: Grab | 1: Queue | 2: Folders | 3: Pro | 4: History & App
    @StateObject private var selectedTabBox = StateBox(0)
    @StateObject private var batchInputExpandedBox = StateBox(false)
    @StateObject private var batchTextBox = StateBox("")
    @StateObject private var historySearchBox = StateBox("")
    @StateObject private var revealedExtPathBox = StateBox<String?>(nil)
    @StateObject private var copiedPathBox = StateBox(false)
    @StateObject private var copiedLogsBox = StateBox(false)
    @StateObject private var isDropTargetedBox = StateBox(false)

    private let presetColumns = [
        GridItem(.flexible(), spacing: 5),
        GridItem(.flexible(), spacing: 5),
        GridItem(.flexible(), spacing: 5),
        GridItem(.flexible(), spacing: 5)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            topHeaderBar

            if service.isWelcomeGatePresented {
                compactWelcomeGateBanner
            }

            appleTabBar

            Group {
                switch selectedTabBox.value {
                case 1:
                    queueTabView
                case 2:
                    foldersTabView
                case 3:
                    proToolsTabView
                case 4:
                    historyAndConnectTabView
                default:
                    grabTabView
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            bottomUtilityBar
        }
        .padding(12)
        .frame(width: 428)
        .background(GlassWindowBackdrop(palette: palette))
        .overlay {
            if isDropTargetedBox.value {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(palette.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .background(palette.accent.opacity(0.10))
                    .overlay {
                        VStack(spacing: 5) {
                            Image(systemName: "arrow.down.doc.fill")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(palette.accent)
                            Text("Drop video URL(s) to queue or preview")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                        }
                    }
                    .padding(6)
            }
        }
        .onDrop(of: [.url, .plainText], isTargeted: $isDropTargetedBox.value) { providers in
            handleDrop(providers: providers)
        }
    }

    // MARK: - Top Header & Tab Bar

    private var topHeaderBar: some View {
        HStack(spacing: 8) {
            if let logo = BrandAssets.logoImage {
                Image(nsImage: logo)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 26, height: 26)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(palette.specularTop, lineWidth: 0.75)
                    )
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text("RM Connect")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Text("3.2")
                        .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                        .foregroundStyle(palette.accentForeground)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(palette.accent))
                }

                HStack(spacing: 5) {
                    Circle()
                        .fill(service.isBridgeListening ? palette.success : palette.warning)
                        .frame(width: 5.5, height: 5.5)
                    Text(
                        service.stage.isActive
                            ? "Active • \(service.progress.percentText)"
                            : (service.isBridgeListening ? "Bridge 127.0.0.1:\(service.bridgePort)" : "Starting bridge…")
                    )
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(service.isBridgeListening ? palette.textSecondary : palette.warning)
                }
            }

            Spacer()

            Picker("", selection: $service.appRunMode) {
                Text("Menu Bar").tag(AppRunMode.menuBarOnly)
                Text("Window").tag(AppRunMode.windowAndMenuBar)
            }
            .pickerStyle(.segmented)
            .controlSize(.mini)
            .frame(width: 122)
            .help("Run exclusively in Menu Bar or with full App Window")
        }
    }

    private var compactWelcomeGateBanner: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text("ফলো ফর আনলক • Follow @byrabbymia")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Text("Unlock all RM Connect Pro tools in 1 click")
                        .font(.system(size: 10))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Button {
                    service.openCreatorInstagram()
                    service.completeCreatorUnlock()
                } label: {
                    Text("Follow & Unlock")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.accentForeground)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.accent))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(9)
        .glassCard(cornerRadius: 11, highlightBorder: palette.accent.opacity(0.65))
    }

    private var appleTabBar: some View {
        let queueLabel = service.downloadQueue.isEmpty ? "Queue" : "Queue (\(service.downloadQueue.count))"
        let tabs: [(Int, String, String)] = [
            (0, "arrow.down.circle", "Grab"),
            (1, "tray.full", queueLabel),
            (2, "folder", "Folders"),
            (3, "slider.horizontal.3", "Pro"),
            (4, "clock.arrow.circlepath", "History")
        ]

        return HStack(spacing: 3) {
            ForEach(tabs, id: \.0) { idx, icon, title in
                let active = selectedTabBox.value == idx
                Button {
                    withAnimation(.easeOut(duration: 0.14)) {
                        selectedTabBox.value = idx
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: icon)
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(title)
                            .font(.system(size: 10.5, weight: active ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(active ? palette.accentForeground : palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(active ? palette.accent : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(palette.inputFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 0.75)
        )
    }

    // MARK: - Tab 0: Grab & Instant Control

    private var grabTabView: some View {
        VStack(alignment: .leading, spacing: 9) {
            quickURLInputPanel

            if service.isFetchingInfo && service.metadata == nil {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small).scaleEffect(0.75)
                    Text("Resolving video info & best quality stream…")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                }
                .padding(9)
                .glassCard(cornerRadius: 10)
            } else if let error = service.fetchErrorMessage {
                miniErrorBanner(error, showRetry: true)
            } else if let meta = service.metadata {
                richPreviewCard(meta)
            }

            if !service.urlInput.isEmpty, let duplicate = service.matchingHistoryItem(for: service.urlInput) {
                HStack(spacing: 6) {
                    Image(systemName: "clock.badge.checkmark")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.warning)
                    Text("Downloaded earlier (\(duplicate.presetLabel))")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button("Reveal") {
                        service.revealHistoryItem(duplicate)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(palette.accent)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 8).fill(palette.warning.opacity(0.12)))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.warning.opacity(0.32), lineWidth: 0.75))
            }

            presetMatrixCard

            if service.stage.isActive {
                activeTransferPanel
            } else if case .completed(let outPath) = service.stage {
                completedBanner(outputPath: outPath)
            } else if case .failed(let message) = service.stage {
                miniErrorBanner(message, showRetry: false)
            }

            if !service.stage.isActive {
                primaryGrabCTA
            } else if service.canEnqueueOrDownload {
                enqueueWhileDownloadingCTA
            }
        }
    }

    private var quickURLInputPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: "link")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.textMuted)

                    TextField(
                        service.stage.isActive ? "Paste next video / LinkedIn URL…" : "Paste YouTube, LinkedIn, IG, X, TikTok URL…",
                        text: $service.urlInput
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.textPrimary)
                    .onChange(of: service.urlInput) { _, newValue in
                        service.handleURLTextChanged(newValue)
                    }
                    .onSubmit {
                        service.enqueueOrDownloadCurrentURL()
                    }

                    if !service.urlInput.isEmpty {
                        Button {
                            service.clearURL()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: 30)
                .background(RoundedRectangle(cornerRadius: 8).fill(palette.inputFill))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))

                Button {
                    service.pasteFromClipboardAndFetch()
                } label: {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 28, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.cardElevated))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Paste URL & Instant Preview")

                Button {
                    service.fetchInfo(force: true)
                } label: {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(service.canFetchInfo ? palette.textPrimary : palette.textMuted)
                        .frame(width: 28, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.cardElevated))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(!service.canFetchInfo)
                .help("Fetch Preview & Stream Metadata")
            }

            HStack(spacing: 6) {
                Button {
                    service.autoMonitorClipboard.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: service.autoMonitorClipboard ? "eye.fill" : "eye")
                            .font(.system(size: 9))
                        Text(service.autoMonitorClipboard ? "Auto Clipboard ON" : "Clipboard Watch")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(service.autoMonitorClipboard ? palette.accentForeground : palette.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(service.autoMonitorClipboard ? palette.accent : palette.inputFill))
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    withAnimation(.easeOut(duration: 0.14)) {
                        selectedTabBox.value = 1
                        batchInputExpandedBox.value = true
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "text.badge.plus")
                            .font(.system(size: 9.5))
                        Text("Batch Paste 5–20 Links")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(palette.accent)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(9)
        .glassCard(cornerRadius: 11)
    }

    private func richPreviewCard(_ meta: VideoMetadata) -> some View {
        let route = service.resolvedDestination
        return HStack(alignment: .top, spacing: 9) {
            ZStack(alignment: .bottomLeading) {
                Group {
                    if let img = service.thumbnailImage {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        ZStack {
                            palette.inputFill
                            Image(systemName: "play.rectangle.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(palette.textMuted)
                        }
                    }
                }
                .frame(width: 98, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                HStack {
                    Button {
                        service.downloadCurrentThumbnail()
                    } label: {
                        Text(service.thumbnailStatusMessage == "Thumbnail saved" ? "JPG ✓" : "Thumb")
                            .font(.system(size: 8.5, weight: .heavy))
                            .foregroundStyle(palette.accentForeground)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(palette.accent))
                    }
                    .buttonStyle(.plain)
                    .disabled(!service.canDownloadThumbnail)

                    Spacer()

                    Text(meta.durationDisplay)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1.5)
                        .background(RoundedRectangle(cornerRadius: 3).fill(Color.black.opacity(0.78)))
                }
                .padding(3)
                .frame(width: 98)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(meta.platform)
                        .font(.system(size: 8.5, weight: .heavy))
                        .foregroundStyle(palette.accentForeground)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(palette.accent))

                    if let res = meta.resolutionLabel {
                        Text(res)
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(palette.accentSoft))
                    }

                    if let codec = meta.videoCodec {
                        Text(codec)
                            .font(.system(size: 8.5, design: .monospaced))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Text(meta.title)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(2)

                Text("Route: \(route.category.shortTag) • \(YTDLPService.abbreviatedDisplayPath(route.path))")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .glassCard(cornerRadius: 11)
    }

    private var presetMatrixCard: some View {
        let route = service.resolvedDestination
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("QUALITY & FORMAT")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(palette.textMuted)
                Spacer()
                Button {
                    selectedTabBox.value = 2
                } label: {
                    Text("→ \(route.category.shortTag)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.accent)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: presetColumns, spacing: 5) {
                ForEach(FormatPreset.allCases) { preset in
                    let selected = service.selectedPreset == preset
                    Button {
                        service.selectedPreset = preset
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: preset.systemImage)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(selected ? palette.accentForeground : palette.accent)
                            Text(preset.shortLabel)
                                .font(.system(size: 9.5, weight: selected ? .heavy : .semibold))
                                .foregroundStyle(selected ? palette.accentForeground : palette.textPrimary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(selected ? palette.accent : palette.inputFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(selected ? palette.accent : palette.border, lineWidth: 0.9)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(service.stage.isActive)
                }
            }
        }
        .padding(9)
        .glassCard(cornerRadius: 11)
    }

    private var activeTransferPanel: some View {
        let title = service.metadata?.title ?? service.urlInput
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small).scaleEffect(0.7)
                    Text(service.progress.stageText)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                }
                Spacer()
                Text(service.progress.percentText)
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
            }

            if !title.isEmpty {
                Text(title)
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            SignalProgressBar(
                fraction: service.progress.fraction,
                isIndeterminate: service.progress.isIndeterminate
            )

            HStack(spacing: 8) {
                Text(service.progress.speedText)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.textPrimary)
                Text("ETA \(service.progress.etaText)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Button("Cancel") {
                    service.cancelDownload()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(palette.error)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(palette.error.opacity(0.14)))
            }
        }
        .padding(9)
        .glassCard(cornerRadius: 11, highlightBorder: palette.accent.opacity(0.60))
    }

    private func completedBanner(outputPath: String?) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 15))
                .foregroundStyle(palette.success)
            VStack(alignment: .leading, spacing: 1) {
                Text("Saved to \(service.resolvedDestination.category.shortTag)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                if let outputPath {
                    Text(URL(fileURLWithPath: outputPath).lastPathComponent)
                        .font(.system(size: 10))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer()
            Button {
                service.copyLastOutputPathToClipboard()
                copiedPathBox.value = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    copiedPathBox.value = false
                }
            } label: {
                Text(copiedPathBox.value ? "Copied!" : "Path")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(palette.inputFill))
            }
            .buttonStyle(.plain)

            Button("Reveal") {
                service.openOutputFolder()
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(palette.accentForeground)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(palette.accent))
        }
        .padding(9)
        .glassCard(cornerRadius: 11, highlightBorder: palette.success.opacity(0.42))
    }

    private func miniErrorBanner(_ message: String, showRetry: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(palette.error)
            Text(message)
                .font(.system(size: 10))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(3)
            Spacer()
            if showRetry {
                Button("Retry") {
                    service.fetchInfo(force: true)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(palette.accentForeground)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6).fill(palette.accent))
            }
        }
        .padding(9)
        .glassCard(cornerRadius: 10, highlightBorder: palette.error.opacity(0.45))
    }

    private var primaryGrabCTA: some View {
        Button {
            service.startDownload()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: service.customization.trimEnabled ? "scissors" : "arrow.down.circle.fill")
                    .font(.system(size: 13.5, weight: .bold))
                Text(
                    service.customization.trimEnabled
                        ? "Download Trimmed \(service.selectedPreset.shortLabel)"
                        : "Download \(service.selectedPreset.shortLabel)"
                )
                .font(.system(size: 12.5, weight: .heavy))
                Text("→ \(service.resolvedDestination.category.shortTag)")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.black.opacity(0.20)))
            }
            .foregroundStyle(service.canStartDownload ? palette.accentForeground : palette.textMuted)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(service.canStartDownload ? palette.accent : palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(service.canStartDownload ? Color.white.opacity(0.18) : palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!service.canStartDownload)
    }

    private var enqueueWhileDownloadingCTA: some View {
        Button {
            service.enqueueOrDownloadCurrentURL()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 12.5, weight: .bold))
                Text("+ Add to Up Next Queue")
                    .font(.system(size: 12, weight: .bold))
            }
            .foregroundStyle(palette.accentForeground)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 9).fill(palette.accent))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tab 1: Sequential Thumbnail Queue & Batch Importer

    private var queueTabView: some View {
        VStack(alignment: .leading, spacing: 9) {
            if service.stage.isActive {
                activeTransferPanel
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("BATCH IMPORT MULTIPLE LINKS")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(palette.textMuted)
                    Spacer()
                    Button(batchInputExpandedBox.value ? "Hide" : "Open Paster") {
                        withAnimation(.easeOut(duration: 0.14)) {
                            batchInputExpandedBox.value.toggle()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(palette.accent)
                }

                if batchInputExpandedBox.value {
                    TextEditor(text: $batchTextBox.value)
                        .font(.system(size: 10.5, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .foregroundStyle(palette.textPrimary)
                        .padding(6)
                        .frame(height: 76)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.inputFill))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))

                    HStack(spacing: 6) {
                        Button("Paste Clipboard") {
                            if let clip = NSPasteboard.general.string(forType: .string) {
                                batchTextBox.value = batchTextBox.value.isEmpty ? clip : (batchTextBox.value + "\n" + clip)
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(palette.inputFill))

                        Spacer()

                        Button {
                            let added = service.enqueueBatchURLs(batchTextBox.value, sourceLabel: "Menu Bar Batch")
                            if added > 0 {
                                batchTextBox.value = ""
                                batchInputExpandedBox.value = false
                            }
                        } label: {
                            Text("Queue All Valid URLs")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(palette.accentForeground)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(palette.accent))
                        }
                        .buttonStyle(.plain)
                        .disabled(batchTextBox.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .padding(9)
            .glassCard(cornerRadius: 11)

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("UP NEXT QUEUE (\(service.downloadQueue.count))")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    if !service.stage.isActive && !service.downloadQueue.isEmpty {
                        Button("Start Next") {
                            service.startNextQueuedItemNow()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(palette.accent)
                    }
                    if !service.downloadQueue.isEmpty {
                        Button("Clear") {
                            service.clearQueue()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(palette.textMuted)
                    }
                }

                if service.downloadQueue.isEmpty {
                    Text("Queue is empty. Paste links or click RM Connect in your browser while downloading to queue multiple videos sequentially.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.textMuted)
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity, alignment: .center)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 5) {
                            ForEach(Array(service.downloadQueue.enumerated()), id: \.element.id) { idx, item in
                                HStack(spacing: 7) {
                                    Text("#\(idx + 1)")
                                        .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                                        .foregroundStyle(palette.textMuted)
                                        .frame(width: 20)

                                    ZStack {
                                        if let img = service.queueThumbnails[item.id] {
                                            Image(nsImage: img)
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } else {
                                            palette.cardElevated
                                            Image(systemName: item.preset.systemImage)
                                                .font(.system(size: 10))
                                                .foregroundStyle(palette.accent)
                                        }
                                    }
                                    .frame(width: 48, height: 28)
                                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

                                    VStack(alignment: .leading, spacing: 1.5) {
                                        Text(item.pageTitle ?? item.url)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(palette.textPrimary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        HStack(spacing: 4) {
                                            Text(item.platform)
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundStyle(palette.accent)
                                            Text("• \(item.preset.shortLabel)")
                                                .font(.system(size: 9, design: .monospaced))
                                                .foregroundStyle(palette.textSecondary)
                                        }
                                    }

                                    Spacer(minLength: 2)

                                    if idx > 0 {
                                        Button {
                                            service.moveQueuedItemUp(id: item.id)
                                        } label: {
                                            Image(systemName: "chevron.up")
                                                .font(.system(size: 9.5, weight: .bold))
                                                .foregroundStyle(palette.textSecondary)
                                                .frame(width: 18, height: 18)
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    Button {
                                        service.removeQueuedItem(id: item.id)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9.5, weight: .bold))
                                            .foregroundStyle(palette.textMuted)
                                            .frame(width: 18, height: 18)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(palette.inputFill))
                            }
                        }
                    }
                    .frame(maxHeight: 220)
                }
            }
            .padding(9)
            .glassCard(cornerRadius: 11)
        }
    }

    // MARK: - Tab 2: Per-Quality Smart Folders (In Menu Bar)

    private var foldersTabView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(isOn: $service.folderRouting.smartRoutingEnabled) {
                    Text("Per-Quality Smart Routing")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                }
                .toggleStyle(.switch)
                .controlSize(.mini)

                Spacer()

                Button {
                    service.setupOrganizedFolders()
                } label: {
                    Text("Auto-Create Folders")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(palette.accentForeground)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(palette.accent))
                }
                .buttonStyle(.plain)
            }
            .padding(9)
            .glassCard(cornerRadius: 11)

            ScrollView {
                VStack(spacing: 6) {
                    compactFolderRow(
                        icon: "folder.fill",
                        title: "Default Fallback Folder",
                        path: service.folderRouting.defaultFolder,
                        isCustom: true,
                        onChoose: { service.chooseOutputFolder() },
                        onOpen: { service.openOutputFolder() },
                        onReset: nil
                    )

                    ForEach(FolderRoutingCategory.allCases) { category in
                        let custom = service.folderRouting.customPath(for: category)
                        compactFolderRow(
                            icon: category.systemImage,
                            title: category.label,
                            path: custom.isEmpty ? service.folderRouting.defaultFolder : custom,
                            isCustom: !custom.isEmpty,
                            onChoose: { service.chooseFolder(for: category) },
                            onOpen: { service.openFolder(for: category) },
                            onReset: custom.isEmpty ? nil : { service.resetFolder(for: category) }
                        )
                    }
                }
            }
            .frame(maxHeight: 295)
        }
    }

    private func compactFolderRow(
        icon: String,
        title: String,
        path: String,
        isCustom: Bool,
        onChoose: @escaping () -> Void,
        onOpen: @escaping () -> Void,
        onReset: (() -> Void)?
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isCustom ? palette.accent : palette.textMuted)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Text(YTDLPService.abbreviatedDisplayPath(path))
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            if let onReset {
                Button("Reset", action: onReset)
                    .buttonStyle(.plain)
                    .font(.system(size: 9.5))
                    .foregroundStyle(palette.textMuted)
            }

            Button(action: onOpen) {
                Image(systemName: "arrow.up.forward.square")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6).fill(palette.inputFill))
            }
            .buttonStyle(.plain)

            Button("Set…", action: onChoose)
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6).fill(palette.cardElevated))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.border, lineWidth: 0.75))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .glassCard(cornerRadius: 10)
    }

    // MARK: - Tab 3: Creator Pro Tools (Full Parity Inside Menu Bar)

    private var proToolsTabView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                // Trimmer
                VStack(alignment: .leading, spacing: 7) {
                    Toggle(isOn: $service.customization.trimEnabled) {
                        Label("Frame-Accurate Clip Trimmer", systemImage: "scissors")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)

                    HStack(spacing: 6) {
                        TextField("00:00", text: $service.customization.trimStart)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, 7)
                            .frame(width: 72, height: 24)
                            .background(RoundedRectangle(cornerRadius: 5).fill(palette.inputFill))
                            .disabled(!service.customization.trimEnabled)

                        Text("→")
                            .foregroundStyle(palette.textMuted)

                        TextField("01:30", text: $service.customization.trimEnd)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, 7)
                            .frame(width: 72, height: 24)
                            .background(RoundedRectangle(cornerRadius: 5).fill(palette.inputFill))
                            .disabled(!service.customization.trimEnabled)

                        Spacer()

                        Toggle("Exact Cut", isOn: $service.customization.forceKeyframeCut)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 10))
                            .foregroundStyle(palette.textSecondary)
                            .disabled(!service.customization.trimEnabled)
                    }
                }
                .padding(9)
                .glassCard(cornerRadius: 10)

                // SponsorBlock, Subtitles, Streams
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("SponsorBlock")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Picker("", selection: $service.customization.sponsorBlock) {
                            ForEach(SponsorBlockMode.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 170)
                    }

                    HStack {
                        Text("Subtitles (.SRT)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Picker("", selection: $service.customization.subtitles) {
                            ForEach(SubtitleMode.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 170)
                    }

                    HStack {
                        Text("Parallel Speed Streams")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Stepper("\(service.customization.concurrentFragments)x", value: $service.customization.concurrentFragments, in: 1...16)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .controlSize(.small)
                    }

                    HStack(spacing: 10) {
                        Toggle("Chapters", isOn: $service.customization.embedChapters)
                            .toggleStyle(.checkbox)
                        Toggle("Metadata", isOn: $service.customization.embedMetadata)
                            .toggleStyle(.checkbox)
                        Toggle("Save JPG Thumb", isOn: $service.customization.alsoSaveThumbnail)
                            .toggleStyle(.checkbox)
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(palette.textSecondary)
                }
                .padding(9)
                .glassCard(cornerRadius: 10)

                // Cookies & Guard Settings
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("Cookie Source")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Picker("", selection: $service.cookieBrowser) {
                            ForEach(CookieBrowser.allCases) { browser in
                                Text(browser.displayName).tag(browser)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 140)

                        Button("cookies.txt…") {
                            service.chooseCookiesFile()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(palette.accent)
                    }

                    HStack {
                        Text("Filename Template")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Picker("", selection: $service.customization.filenameTemplatePreset) {
                            ForEach(FilenameTemplatePreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 170)
                    }

                    Toggle("Skip duplicates automatically in Batch/Extension", isOn: $service.duplicateGuardEnabled)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.textPrimary)

                    Toggle("Play subtle completion chime", isOn: $service.playSoundOnFinish)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.textPrimary)
                }
                .padding(9)
                .glassCard(cornerRadius: 10)
            }
        }
        .frame(maxHeight: 335)
    }

    // MARK: - Tab 4: History, Extension & Settings

    private var historyAndConnectTabView: some View {
        let query = historySearchBox.value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredHistory = service.downloadHistory.filter {
            query.isEmpty ||
            $0.title.lowercased().contains(query) ||
            $0.platform.lowercased().contains(query)
        }

        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                // Recent Downloads with Search
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text("RECENT DOWNLOADS (\(filteredHistory.count))")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(palette.textMuted)
                        Spacer()
                        if !service.downloadHistory.isEmpty {
                            Button("Clear") { service.clearHistory() }
                                .buttonStyle(.plain)
                                .font(.system(size: 9.5))
                                .foregroundStyle(palette.textMuted)
                        }
                    }

                    TextField("Search saved clips by title or site…", text: $historySearchBox.value)
                        .textFieldStyle(.plain)
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(RoundedRectangle(cornerRadius: 7).fill(palette.inputFill))

                    if filteredHistory.isEmpty {
                        Text("No matching downloads yet.")
                            .font(.system(size: 10))
                            .foregroundStyle(palette.textMuted)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(filteredHistory.prefix(8)) { item in
                            HStack(spacing: 6) {
                                Text(item.presetLabel)
                                    .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(palette.accentForeground)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(palette.accent))

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(palette.textPrimary)
                                        .lineLimit(1)
                                    Text("\(item.platform) • \(item.routingLabel)")
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundStyle(palette.textMuted)
                                }
                                Spacer()
                                Button("Reveal") { service.revealHistoryItem(item) }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(palette.accent)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(palette.inputFill))
                        }
                    }
                }
                .padding(9)
                .glassCard(cornerRadius: 11)

                // Extension & System Controls
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("BROWSER EXTENSION & ENGINE")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(palette.textMuted)
                        Spacer()
                        Text("127.0.0.1:\(service.bridgePort)")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(service.isBridgeListening ? palette.success : palette.warning)
                    }

                    HStack(spacing: 6) {
                        Button {
                            revealedExtPathBox.value = service.installAndRevealBrowserExtension()
                        } label: {
                            Label(
                                revealedExtPathBox.value == nil ? "Reveal Extension" : "Path Copied ✓",
                                systemImage: "puzzlepiece.extension.fill"
                            )
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(palette.accentForeground)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(palette.accent))
                        }
                        .buttonStyle(.plain)

                        Button {
                            service.updateYtDlpEngine()
                        } label: {
                            Text(service.isUpdatingYtDlp ? "Updating…" : (service.ytDlpVersionText.map { "yt-dlp \($0)" } ?? "Update yt-dlp"))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(palette.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 7).fill(palette.inputFill))
                        }
                        .buttonStyle(.plain)
                        .disabled(service.isUpdatingYtDlp)

                        Button {
                            service.copyLogsToClipboard()
                            copiedLogsBox.value = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                copiedLogsBox.value = false
                            }
                        } label: {
                            Text(copiedLogsBox.value ? "Logs ✓" : "Copy Logs")
                                .font(.system(size: 10))
                                .foregroundStyle(palette.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 7).fill(palette.inputFill))
                        }
                        .buttonStyle(.plain)
                    }

                    Toggle("Launch silently in background when Mac starts", isOn: $service.launchAtLogin)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.textPrimary)

                    Toggle("Pop open Window when browser grabs", isOn: $service.autoBringToFrontOnGrab)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.textPrimary)

                    HStack {
                        Text("Theme")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Picker("", selection: $service.themeMode) {
                            Text("Electric").tag(AppThemeMode.electricGlass)
                            Text("Apple").tag(AppThemeMode.appleGlass)
                            Text("Ink").tag(AppThemeMode.inkBlack)
                        }
                        .pickerStyle(.segmented)
                        .controlSize(.mini)
                        .frame(width: 200)
                    }
                }
                .padding(9)
                .glassCard(cornerRadius: 11)
            }
        }
        .frame(maxHeight: 335)
    }

    // MARK: - Bottom Bar & Drop Helper

    private var bottomUtilityBar: some View {
        HStack(spacing: 6) {
            Button(action: onOpenMainWindow) {
                HStack(spacing: 5) {
                    Image(systemName: "macwindow")
                        .font(.system(size: 10.5))
                    Text("Full Window")
                        .font(.system(size: 10.5, weight: .bold))
                }
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 9)
                .frame(height: 27)
                .background(RoundedRectangle(cornerRadius: 7).fill(palette.cardElevated))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 0.75))
            }
            .buttonStyle(.plain)

            Button {
                service.openOutputFolder()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 10))
                    Text("Folder")
                        .font(.system(size: 10.5, weight: .medium))
                }
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 8)
                .frame(height: 27)
                .background(RoundedRectangle(cornerRadius: 7).fill(palette.inputFill))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(palette.border, lineWidth: 0.75))
            }
            .buttonStyle(.plain)

            Button {
                service.openCreatorInstagram()
            } label: {
                Text("@byrabbymia")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.accent)
            }
            .buttonStyle(.plain)

            Spacer()

            Button("Quit") {
                NSApp.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(palette.textMuted)
            .padding(.horizontal, 6)
            .frame(height: 27)
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.url.identifier) { item, _ in
                    let raw: String? = (item as? URL)?.absoluteString
                        ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
                    if let raw {
                        Task { @MainActor in _ = service.handleDroppedText(raw) }
                    }
                }
                handled = true
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) { item, _ in
                    let raw: String? = (item as? String)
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
