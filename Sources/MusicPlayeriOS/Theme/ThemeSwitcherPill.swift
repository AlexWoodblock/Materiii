import SwiftUI

struct ThemeSwitcherPill: View {
    @Environment(\.playerAccentColor)
    private var accentColor

    @AppStorage(AppTheme.storageKey)
    private var selectedThemeRawValue = AppTheme.system.rawValue

    var body: some View {
        HStack(spacing: PlayerStyles.pillHorizontalSpacing) {
            ForEach(AppTheme.allCases) { theme in
                Button {
                    selectedThemeRawValue = theme.rawValue
                } label: {
                    Image(systemName: theme.systemImage)
                        .font(.system(size: PlayerStyles.smallerIconSize))
                        .foregroundStyle(
                            theme.rawValue == selectedThemeRawValue ? accentColor : .secondary
                        )
                }
                .buttonStyle(BounceButtonStyle())
                .accessibilityLabel(theme.accessibilityLabel)
                .accessibilityAddTraits(theme.rawValue == selectedThemeRawValue ? .isSelected : [])
            }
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
