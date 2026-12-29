import SwiftUI

struct ThemeSwitcherPill: View {
    @Environment(\.playerAccentColor)
    private var accentColor

    @AppStorage(AppTheme.storageKey)
    private var selectedThemeRawValue = AppTheme.system.rawValue

    @State private var isExpanded = false

    private var selectedTheme: AppTheme {
        AppTheme(rawValue: selectedThemeRawValue) ?? .system
    }

    private var expansionAnimation: Animation {
        .spring(
            response: PlayerStyles.themeSwitcherSpringResponse,
            dampingFraction: PlayerStyles.themeSwitcherSpringDamping
        )
    }

    var body: some View {
        HStack(spacing: isExpanded ? PlayerStyles.pillHorizontalSpacing : 0) {
            if isExpanded {
                ForEach(AppTheme.allCases) { theme in
                    themeOption(theme)
                        .transition(optionTransition)
                }
            } else {
                Button {
                    withAnimation(expansionAnimation) {
                        isExpanded = true
                    }
                } label: {
                    Image(systemName: selectedTheme.systemImage)
                        .font(.system(size: PlayerStyles.smallerIconSize))
                        .foregroundStyle(accentColor)
                }
                .buttonStyle(BounceButtonStyle())
                .accessibilityLabel(selectedTheme.accessibilityLabel)
                .transition(optionTransition)
            }
        }
        .padding(.horizontal, PlayerStyles.pillEdgePadding)
        .padding(.vertical, PlayerStyles.pillVerticalPadding)
        .background(glassPillBackground())
        .animation(expansionAnimation, value: isExpanded)
    }

    private var optionTransition: AnyTransition {
        .scale(scale: PlayerStyles.themeSwitcherOptionTransitionScale)
            .combined(with: .opacity)
    }

    private func themeOption(_ theme: AppTheme) -> some View {
        Button {
            withAnimation(expansionAnimation) {
                selectedThemeRawValue = theme.rawValue
                isExpanded = false
            }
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
