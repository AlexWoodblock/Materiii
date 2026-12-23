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
    private static let unknownDurationPlaceholder = "--:--"
    private static let minimumProgress: Double = 0
    private static let maximumProgress: Double = 1

    let showsTrackDetails: Bool
    let metadataTrackID: URL?
    let trackTransitionDirection: TrackTransitionDirection
    let trackName: String
    let fileName: String
    let title: String?
    let author: String?
    let game: String?
    let system: String?
    let hasLoadError: Bool
    let isPlaying: Bool
    let isLooping: Bool
    let isShuffled: Bool
    let elapsedSeconds: TimeInterval
    let totalSeconds: TimeInterval
    let disabled: Bool
    let onPrevious: () async -> Void
    let onTogglePlayPause: () async -> Void
    let onNext: () async -> Void
    let onToggleLooping: () async -> Void
    let onToggleShuffle: () async -> Void
    let onShowQueue: () -> Void
    let onSelectPlaylist: () -> Void
    let onAddTracks: () -> Void

    var body: some View {
        VStack(spacing: PlayerStyles.interSectionSpacing) {
            ZStack {
                VStack(spacing: PlayerStyles.interSectionSpacing) {
                    ZStack {
                        VStack(spacing: PlayerStyles.interSectionSpacing) {
                            trackFileNameSection
                            metadataSection
                        }
                        .id(metadataTrackID)
                        .transition(metadataTransition)
                    }
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .animation(
                        .easeInOut(duration: PlayerStyles.metadataTransitionDuration),
                        value: metadataTrackID
                    )
                    progressSection
                }
                .opacity(showsTrackDetails ? 1 : 0)
                .allowsHitTesting(showsTrackDetails)
                .accessibilityHidden(!showsTrackDetails)

                if !showsTrackDetails {
                    emptyStateSection
                }
            }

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
                            Task { await onToggleShuffle() }
                        } label: {
                            Image(systemName: SystemImages.shuffle)
                                .font(.system(size: PlayerStyles.smallerIconSize))
                                .foregroundStyle(isShuffled ? Color.accentColor : .secondary)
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

    private var emptyStateSection: some View {
        VStack(spacing: PlayerStyles.emptyStateButtonSpacing) {
            emptyStateButton(
                title: String(localized: .playerSelectPlaylist),
                systemImage: SystemImages.musicNoteList,
                action: onSelectPlaylist
            )
            emptyStateButton(
                title: String(localized: .playerAddTracks),
                systemImage: SystemImages.plus,
                action: onAddTracks
            )
        }
    }

    private func emptyStateButton(
        title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: PlayerStyles.emptyStateButtonIconSpacing) {
                Image(systemName: systemImage)
                    .font(.system(size: PlayerStyles.smallerIconSize))
                    .foregroundStyle(Color.accentColor)
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, PlayerStyles.emptyStateButtonHorizontalPadding)
            .padding(.vertical, PlayerStyles.emptyStateButtonVerticalPadding)
            .background(glassEmptyStateButtonBackground())
        }
        .buttonStyle(BounceButtonStyle())
        .frame(maxWidth: PlayerStyles.emptyStateButtonMaxWidth)
    }

    private func glassEmptyStateButtonBackground() -> some View {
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

    private var trackFileNameSection: some View {
        Text(fileName)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity)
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
            Text(displayText(title))
                .font(.title2)
                .bold()
                .lineLimit(1)
                .truncationMode(.tail)
            Text(displayText(author))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Text(displayText(game))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Text(displayText(system))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: .infinity)
    }

    private var metadataTransition: AnyTransition {
        switch trackTransitionDirection {
        case .forward:
            .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            )
        case .backward:
            .asymmetric(
                insertion: .move(edge: .leading).combined(with: .opacity),
                removal: .move(edge: .trailing).combined(with: .opacity)
            )
        }
    }

    private func displayText(_ value: String?) -> String {
        guard let value, !value.isEmpty else { return "-" }
        return value
    }

    private var progressSection: some View {
        let rawElapsed = hasLoadError ? Self.errorPlaceholderElapsed : elapsedSeconds
        let total = hasLoadError ? Self.errorPlaceholderTotal : totalSeconds
        let hasKnownDuration = total > 0
        let elapsed = hasKnownDuration ? min(rawElapsed, total) : rawElapsed
        let progress = hasKnownDuration
            ? min(max(elapsed / total, Self.minimumProgress), Self.maximumProgress)
            : Self.minimumProgress
        return VStack(spacing: PlayerStyles.innerSectionSpacing) {
            ProgressView(value: progress)
                .tint(.accentColor)
                .opacity(hasKnownDuration ? 1 : 0)
                .accessibilityHidden(!hasKnownDuration)
            HStack {
                Text(formatted(elapsed))
                Spacer()
                Text(hasKnownDuration ? formatted(total) : Self.unknownDurationPlaceholder)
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
