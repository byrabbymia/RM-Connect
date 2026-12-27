import RMConnectCore
import SwiftUI

struct FollowUnlockOverlayView: View {
    @ObservedObject var service: YTDLPService
    @Environment(\.palette) private var palette

    @StateObject private var pulsePhaseBox = StateBox(false)
    @StateObject private var glowRotationBox = StateBox(0.0)
    @StateObject private var followStartedBox = StateBox(false)
    @StateObject private var unlockProgressBox = StateBox(0.0)
    @StateObject private var isReadyToUnlockBox = StateBox(false)
    @StateObject private var isUnlockingOutBox = StateBox(false)

    private var pulsePhase: Bool {
        get { pulsePhaseBox.value }
        nonmutating set { pulsePhaseBox.value = newValue }
    }

    private var glowRotation: Double {
        get { glowRotationBox.value }
        nonmutating set { glowRotationBox.value = newValue }
    }

    private var followStarted: Bool {
        get { followStartedBox.value }
        nonmutating set { followStartedBox.value = newValue }
    }

    private var unlockProgress: Double {
        get { unlockProgressBox.value }
        nonmutating set { unlockProgressBox.value = newValue }
    }

    private var isReadyToUnlock: Bool {
        get { isReadyToUnlockBox.value }
        nonmutating set { isReadyToUnlockBox.value = newValue }
    }

    private var isUnlockingOut: Bool {
        get { isUnlockingOutBox.value }
        nonmutating set { isUnlockingOutBox.value = newValue }
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color(hex: 0x05070D, alpha: 0.90))
                .background(.ultraThinMaterial)
                .ignoresSafeArea()

            // Animated curved Electric Blue background arcs
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                palette.accent.opacity(pulsePhase ? 0.34 : 0.18),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: 230
                        )
                    )
                    .frame(width: 460, height: 460)
                    .scaleEffect(pulsePhase ? 1.06 : 0.94)

                RoundedRectangle(cornerRadius: 68, style: .continuous)
                    .strokeBorder(
                        AngularGradient(
                            colors: [
                                palette.accent,
                                Color(hex: 0x7FA2FF, alpha: 0.65),
                                palette.accent.opacity(0.12),
                                palette.accent
                            ],
                            center: .center,
                            angle: .degrees(glowRotation)
                        ),
                        lineWidth: 2
                    )
                    .frame(width: 430, height: 390)
                    .opacity(0.45)
            }
            .drawingGroup(opaque: false)
            .allowsHitTesting(false)

            VStack(spacing: 16) {
                // Animated Brand Emblem
                ZStack {
                    Circle()
                        .stroke(palette.accent.opacity(0.35), lineWidth: 2)
                        .frame(width: 82, height: 82)
                        .scaleEffect(pulsePhase ? 1.14 : 0.98)
                        .opacity(pulsePhase ? 0.35 : 0.85)

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [palette.accent, Color(hex: 0x1D3EC8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 68, height: 68)
                        .shadow(color: palette.accent.opacity(0.55), radius: 18, y: 4)

                    if let logo = BrandAssets.logoImage {
                        Image(nsImage: logo)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 58, height: 58)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    } else {
                        Text("RM")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundStyle(palette.accentForeground)
                    }
                }
                .padding(.top, 4)

                // Bilingual Follow for Unlock badge
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(palette.accent)
                        .frame(width: 7, height: 7)
                    Text("ফলো ফর আনলক  •  FOLLOW FOR UNLOCK")
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.06)))
                .overlay(Capsule().strokeBorder(palette.accent.opacity(0.45), lineWidth: 1))

                VStack(spacing: 6) {
                    Text("Unlock RM Connect")
                        .font(.system(size: 23, weight: .heavy, design: .rounded))
                        .foregroundStyle(palette.textPrimary)

                    Text("ফ্রি ৪K ভিডিও, থাম্বনেইল JPG ও ব্রাউজার এক্সটেনশন আনলক করতে আমার Instagram-এ ফলো করুন")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                }

                // Creator Instagram Card (@byrabbymia)
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(palette.accent.opacity(0.20))
                            .frame(width: 38, height: 38)
                        Image(systemName: "camera.aperture")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(palette.accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text("@byrabbymia")
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.textPrimary)
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(palette.accent)
                        }
                        Text("Instagram  •  Creator of RM Connect")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.textSecondary)
                    }

                    Spacer()

                    Text(isReadyToUnlock ? "OPENED ✓" : (followStarted ? "FOLLOWING…" : "INSTAGRAM"))
                        .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                        .foregroundStyle(isReadyToUnlock ? palette.success : palette.accentForeground)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(isReadyToUnlock ? palette.success.opacity(0.18) : palette.accent)
                        )
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color(hex: 0x0E1320, alpha: 0.92))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(palette.accent.opacity(0.50), lineWidth: 1)
                )

                // Interactive Follow -> Animated Unlock CTA
                if !followStarted {
                    Button {
                        startFollowUnlockSequence()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "person.badge.plus.fill")
                                .font(.system(size: 14, weight: .bold))
                            Text("Follow @byrabbymia & Unlock")
                                .font(.system(size: 13.5, weight: .heavy))
                        }
                        .foregroundStyle(palette.accentForeground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(palette.accent)
                        )
                        .shadow(color: palette.accent.opacity(0.45), radius: 14, y: 4)
                    }
                    .buttonStyle(.plain)
                } else if !isReadyToUnlock {
                    VStack(spacing: 8) {
                        SignalProgressBar(fraction: unlockProgress, isIndeterminate: false)
                        Text("Instagram খুলে গেছে (@byrabbymia) — ফলো করলেই সাথে সাথে আনলক হচ্ছে…")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .padding(.vertical, 4)
                } else {
                    Button {
                        finishUnlock()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isUnlockingOut ? "checkmark.circle.fill" : "lock.open.fill")
                                .font(.system(size: 14, weight: .bold))
                            Text(isUnlockingOut ? "Unlocked! Launching…" : "ফলো করেছি — Unlock RM Connect →")
                                .font(.system(size: 13.5, weight: .heavy))
                        }
                        .foregroundStyle(palette.accentForeground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(palette.success)
                        )
                        .shadow(color: palette.success.opacity(0.40), radius: 12, y: 4)
                    }
                    .buttonStyle(.plain)
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
                }
            }
            .padding(24)
            .frame(width: 448)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(hex: 0x080B12, alpha: 0.96))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [palette.accent.opacity(0.70), Color.white.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.25
                    )
            )
            .shadow(color: Color.black.opacity(0.65), radius: 34, y: 14)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                pulsePhase = true
            }
            withAnimation(.linear(duration: 9.0).repeatForever(autoreverses: false)) {
                glowRotation = 360
            }
        }
    }

    private func startFollowUnlockSequence() {
        service.openCreatorInstagram()
        withAnimation(.easeOut(duration: 0.25)) {
            followStarted = true
            unlockProgress = 0.08
        }

        Task { @MainActor in
            let steps = 28
            for step in 1...steps {
                try? await Task.sleep(for: .milliseconds(90))
                let frac = Double(step) / Double(steps)
                withAnimation(.linear(duration: 0.09)) {
                    unlockProgress = frac
                }
            }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                isReadyToUnlock = true
            }
        }
    }

    private func finishUnlock() {
        withAnimation(.easeOut(duration: 0.18)) {
            isUnlockingOut = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            withAnimation(.easeOut(duration: 0.22)) {
                service.completeCreatorUnlock()
            }
        }
    }
}
