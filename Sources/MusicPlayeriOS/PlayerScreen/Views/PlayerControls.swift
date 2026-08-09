import Core
import SwiftUI

struct BounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .tint(Color.accentColor)
            .scaleEffect(configuration.isPressed ? PlayerStyles.buttonPressedScale : 1.0)
            .animation(
                .spring(response: PlayerStyles.buttonSpringResponse, dampingFraction: PlayerStyles.buttonSpringDamping),
                value: configuration.isPressed
            )
    }
}

struct PlayerControls: View {
    private static let errorPlaceholderElapsed: TimeInterval = 0
    private static let errorPlaceholderTotal: TimeInterval = 1

    let trackName: String
    let title: String?
    let author: String?
    let game: String?
    let hasLoadError: Bool
    let isPlaying: Bool
    let isLooping: Bool
    let elapsedSeconds: TimeInterval
    let totalSeconds: TimeInterval
    let disabled: Bool
    let onPrevious: () async -> Void
    let onTogglePlayPause: () async -> Void
    let onNext: () async -> Void
    let onToggleLooping: () async -> Void
    let onShowQueue: () -> Void

    var body: some View {
        VStack(spacing: PlayerStyles.interSectionSpacing) {
            trackNameSection
            metadataSection
            progressSection

            VStack(spacing: PlayerStyles.bottomRowVerticalSpacing) {
                HStack(spacing: PlayerStyles.glassButtonSpacing) {
                    Button {
                        Task { await onPrevious() }
                    } label: {
                        Image(systemName: SystemImages.backward)
                            .font(.system(size: PlayerStyles.smallIconSize))
                            .foregroundStyle(Color.accentColor)
                            .background(glassBackground(size: PlayerStyles.glassRadiusSmall))
                    }
                    .buttonStyle(BounceButtonStyle())
                    .disabled(disabled)
                    .opacity(disabled ? PlayerStyles.disabledOpacity : 1)

                    Button {
                        Task { await onTogglePlayPause() }
                    } label: {
                        Image(systemName: isPlaying ? SystemImages.pause : SystemImages.play)
                            .font(.system(size: PlayerStyles.largeIconSize))
                            .foregroundStyle(Color.accentColor)
                            .background(glassBackground(size: PlayerStyles.glassRadiusLarge))
                    }
                    .buttonStyle(BounceButtonStyle())
                    .disabled(disabled || hasLoadError)
                    .opacity(disabled || hasLoadError ? PlayerStyles.disabledOpacity : 1)

                    Button {
                        Task { await onNext() }
                    } label: {
                        Image(systemName: SystemImages.forward)
                            .font(.system(size: PlayerStyles.smallIconSize))
                            .foregroundStyle(Color.accentColor)
                            .background(glassBackground(size: PlayerStyles.glassRadiusSmall))
                    }
                    .buttonStyle(BounceButtonStyle())
                    .disabled(disabled)
                    .opacity(disabled ? PlayerStyles.disabledOpacity : 1)
                }

                HStack {
                    Spacer()

                    HStack(spacing: PlayerStyles.pillHorizontalSpacing) {
                        Button {
                            onShowQueue()
                        } label: {
                            Image(systemName: SystemImages.listBullet)
                                .font(.system(size: PlayerStyles.smallerIconSize))
                                .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(BounceButtonStyle())
                        .disabled(disabled)
                        .opacity(disabled ? PlayerStyles.disabledOpacity : 1)

                        Button {
                            Task { await onToggleLooping() }
                        } label: {
                            Image(systemName: SystemImages.repeat)
                                .font(.system(size: PlayerStyles.smallerIconSize))
                                .foregroundStyle(isLooping ? Color.accentColor : .secondary)
                        }
                        .buttonStyle(BounceButtonStyle())
                        .disabled(disabled || hasLoadError)
                        .opacity(disabled || hasLoadError ? PlayerStyles.disabledOpacity : 1)
                    }
                    .padding(.horizontal, PlayerStyles.pillEdgePadding)
                    .padding(.vertical, PlayerStyles.pillVerticalPadding)
                    .background(glassPillBackground())

                    Spacer()
                }
            }
        }
        .padding(PlayerStyles.controlsPadding)
    }

    private func glassPillBackground() -> some View {
        Capsule()
            .fill(PlayerStyles.glassMaterial)
            .shadow(
                color: .black.opacity(PlayerStyles.shadowOpacity),
                radius: PlayerStyles.baseUnit,
                x: 0,
                y: PlayerStyles.baseUnit / 2
            )
            .overlay(Capsule()
                .stroke(
                    PlayerStyles.glassStrokeColor.opacity(PlayerStyles.strokeOpacity),
                    lineWidth: PlayerStyles.strokeLineWidth
                ))
    }

    private var trackNameSection: some View {
        Text(trackName)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
    }

    private func glassBackground(size: CGFloat) -> some View {
        Circle()
            .fill(PlayerStyles.glassMaterial)
            .frame(width: size, height: size)
            .shadow(
                color: .black.opacity(PlayerStyles.shadowOpacity),
                radius: PlayerStyles.baseUnit,
                x: 0,
                y: PlayerStyles.baseUnit / 2
            )
            .overlay(Circle()
                .stroke(
                    PlayerStyles.glassStrokeColor.opacity(PlayerStyles.strokeOpacity),
                    lineWidth: PlayerStyles.strokeLineWidth
                ))
    }

    private var metadataSection: some View {
        VStack(spacing: PlayerStyles.innerSectionSpacing) {
            if hasLoadError {
                Text(String(localized: "metadata.unknown")).font(.title2).bold()
                Text(String(localized: "metadata.unknown")).font(.subheadline).foregroundStyle(.secondary)
                Text(String(localized: "metadata.unknown")).font(.subheadline).foregroundStyle(.secondary)
            } else {
                if let title {
                    Text(title).font(.title2).bold()
                }
                if let author {
                    Text(author).font(.subheadline).foregroundStyle(.secondary)
                }
                if let game {
                    Text(game).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var progressSection: some View {
        let elapsed = hasLoadError ? Self.errorPlaceholderElapsed : elapsedSeconds
        let total = hasLoadError ? Self.errorPlaceholderTotal : totalSeconds
        return VStack(spacing: PlayerStyles.innerSectionSpacing) {
            ProgressView(value: total > 0 ? elapsed / total : 0)
                .tint(.accentColor)
            HStack {
                Text(formatted(elapsed))
                Spacer()
                Text(formatted(total))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private func formatted(_ interval: TimeInterval) -> String {
        let minutes = Int(interval) / 60
        let seconds = Int(interval) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
