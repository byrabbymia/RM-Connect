import RMConnectCore
import SwiftUI

struct URLInputCard: View {
    @ObservedObject var service: YTDLPService
    @FocusState private var isURLFocused: Bool
    @Environment(\.palette) private var palette
    @StateObject private var batchOpenBox = StateBox(false)
    @StateObject private var batchLinksBox = StateBox("")

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "link")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isURLFocused ? palette.accent : palette.textMuted)

                    TextField("Paste YouTube, LinkedIn, Instagram, X, TikTok, Vimeo, or .m3u8…", text: $service.urlInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(palette.textPrimary)
                        .focused($isURLFocused)
                        .onChange(of: service.urlInput) { _, newValue in
                            service.handleURLTextChanged(newValue)
                        }
                        .onSubmit {
                            if service.stage.isActive {
                                service.enqueueOrDownloadCurrentURL()
                            } else {
                                service.fetchInfo(force: true)
                            }
                        }

                    if !service.urlInput.isEmpty {
                        IconMicroButton(
                            systemName: "xmark.circle.fill",
                            helpText: "Clear URL"
                        ) {
                            service.clearURL()
                        }
                    }

                    IconMicroButton(
                        systemName: "doc.on.clipboard",
                        helpText: "Paste Link & Instant Preview"
                    ) {
                        service.pasteFromClipboardAndFetch()
                    }
                }
                .padding(.horizontal, 11)
                .frame(height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(palette.inputFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(
                            isURLFocused ? palette.accent : palette.border,
                            lineWidth: isURLFocused ? 1.35 : 1
                        )
                )

                FetchButton(
                    isFetching: service.isFetchingInfo,
                    isEnabled: service.canFetchInfo
                ) {
                    service.fetchInfo(force: true)
                }

                Button {
                    withAnimation(.easeOut(duration: 0.14)) {
                        batchOpenBox.value.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "text.badge.plus")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("Batch")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(batchOpenBox.value ? palette.accentForeground : palette.textPrimary)
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(batchOpenBox.value ? palette.accent : palette.inputFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(batchOpenBox.value ? palette.accent : palette.border, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help("Paste multiple video links at once to queue sequentially")

                if service.stage.isActive {
                    Button {
                        service.enqueueOrDownloadCurrentURL()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text("Queue")
                                .font(.system(size: 12.5, weight: .bold))
                        }
                        .foregroundStyle(service.canEnqueueOrDownload ? palette.accentForeground : palette.textMuted)
                        .padding(.horizontal, 11)
                        .frame(height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(service.canEnqueueOrDownload ? palette.accent : palette.card)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!service.canEnqueueOrDownload)
                    .help("Add this video to Up Next download queue")
                }
            }

            HStack(spacing: 8) {
                Text("Instant preview on paste • Drag & drop URLs/cookies.txt • Zero-click Menu Bar")
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.textMuted)

                Spacer()

                Button {
                    service.autoMonitorClipboard.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: service.autoMonitorClipboard ? "eye.fill" : "eye")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(service.autoMonitorClipboard ? "Clipboard Watch ON" : "Clipboard Watch")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(service.autoMonitorClipboard ? palette.accentForeground : palette.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(
                        Capsule()
                            .fill(service.autoMonitorClipboard ? palette.accent : palette.inputFill)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(service.autoMonitorClipboard ? palette.accent : palette.border, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help("Automatically detect & preview copied video links in the background")
            }

            if batchOpenBox.value {
                VStack(alignment: .leading, spacing: 6) {
                    TextEditor(text: $batchLinksBox.value)
                        .font(.system(size: 11, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .foregroundStyle(palette.textPrimary)
                        .padding(7)
                        .frame(height: 78)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.inputFill))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1))

                    HStack(spacing: 8) {
                        Text("Paste 5–20 links (one per line) to queue sequentially")
                            .font(.system(size: 10))
                            .foregroundStyle(palette.textMuted)
                        Spacer()
                        Button("Queue All Links") {
                            let added = service.enqueueBatchURLs(batchLinksBox.value, sourceLabel: "Desktop Batch")
                            if added > 0 {
                                batchLinksBox.value = ""
                                batchOpenBox.value = false
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.accentForeground)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(palette.accent))
                        .disabled(batchLinksBox.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.top, 2)
            }

            if !service.urlInput.isEmpty, let dup = service.matchingHistoryItem(for: service.urlInput) {
                HStack(spacing: 7) {
                    Image(systemName: "clock.badge.checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.warning)
                    Text("Already downloaded earlier (\(dup.presetLabel) → \(dup.routingLabel))")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button("Reveal File") {
                        service.revealHistoryItem(dup)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(palette.accent)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 8).fill(palette.warning.opacity(0.11)))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.warning.opacity(0.32), lineWidth: 0.75))
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 13)
    }
}

private struct FetchButton: View {
    let isFetching: Bool
    let isEnabled: Bool
    let action: () -> Void

    @Environment(\.palette) private var palette
    @StateObject private var hoverBox = StateBox(false)

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isFetching {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.75)
                } else {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(isFetching ? "Fetching" : "Preview")
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .foregroundStyle(isEnabled ? palette.textPrimary : palette.textMuted)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(hoverBox.value && isEnabled ? palette.cardElevated : palette.inputFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(
                        isEnabled
                            ? (hoverBox.value ? palette.accent : palette.borderHover)
                            : palette.border,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .onHover { hoverBox.value = $0 }
        .animation(.easeOut(duration: 0.14), value: hoverBox.value)
    }
}

struct IconMicroButton: View {
    let systemName: String
    let helpText: String
    let action: () -> Void

    @Environment(\.palette) private var palette
    @StateObject private var hoverBox = StateBox(false)

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(hoverBox.value ? palette.textPrimary : palette.textSecondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(hoverBox.value ? Color.white.opacity(0.10) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .help(helpText)
        .onHover { hoverBox.value = $0 }
        .animation(.easeOut(duration: 0.12), value: hoverBox.value)
    }
}
