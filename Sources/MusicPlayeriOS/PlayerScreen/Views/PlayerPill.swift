import Core
import SwiftUI

struct PlayerPill: View {
    @Environment(\.playerAccentColor)
    private var accentColor

    let isShuffled: Bool
    let isLooping: Bool
    let disabled: Bool
    let hasLoadError: Bool
    let onShowQueue: () -> Void
    let onToggleShuffle: () async -> Void
    let onToggleLooping: () async -> Void

    var body: some View {
        HStack(spacing: PlayerStyles.pillHorizontalSpacing) {
            Button {
                onShowQueue()
            } label: {
                Image(systemName: SystemImages.listBullet)
                    .font(.system(size: PlayerStyles.smallerIconSize))
                    .foregroundStyle(accentColor)
            }
            .buttonStyle(BounceButtonStyle())
            .disabled(disabled)
            .opacity(disabled ? PlayerStyles.disabledOpacity : 1)

            Button {
                Task { await onToggleShuffle() }
            } label: {
                Image(systemName: SystemImages.shuffle)
                    .font(.system(size: PlayerStyles.smallerIconSize))
                    .foregroundStyle(isShuffled ? accentColor : .secondary)
            }
            .buttonStyle(BounceButtonStyle())
            .disabled(disabled)
            .opacity(disabled ? PlayerStyles.disabledOpacity : 1)

            Button {
                Task { await onToggleLooping() }
            } label: {
                Image(systemName: SystemImages.repeat)
                    .font(.system(size: PlayerStyles.smallerIconSize))
                    .foregroundStyle(isLooping ? accentColor : .secondary)
            }
            .buttonStyle(BounceButtonStyle())
            .disabled(disabled || hasLoadError)
            .opacity(disabled || hasLoadError ? PlayerStyles.disabledOpacity : 1)
        }
        .padding(.horizontal, PlayerStyles.pillEdgePadding)
        .padding(.vertical, PlayerStyles.pillVerticalPadding)
        .background(glassPillBackground())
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
            .overlay(
                Capsule()
                    .stroke(
                        PlayerStyles.glassStrokeColor.opacity(PlayerStyles.strokeOpacity),
                        lineWidth: PlayerStyles.strokeLineWidth
                    )
            )
    }
}
