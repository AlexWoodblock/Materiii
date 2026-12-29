import SwiftUI

struct ExpandableOptionPill<Option: Equatable & Identifiable, Icon: View>: View {
    @Environment(\.playerAccentColor)
    private var accentColor

    let options: [Option]
    @Binding var selection: Option
    let accessibilityLabel: (Option) -> String
    let icon: (Option) -> Icon

    @State private var isExpanded = false

    private var expansionAnimation: Animation {
        .spring(
            response: PlayerStyles.themeSwitcherSpringResponse,
            dampingFraction: PlayerStyles.themeSwitcherSpringDamping
        )
    }

    private var optionTransition: AnyTransition {
        .scale(scale: PlayerStyles.themeSwitcherOptionTransitionScale)
            .combined(with: .opacity)
    }

    var body: some View {
        HStack(spacing: isExpanded ? PlayerStyles.pillHorizontalSpacing : 0) {
            if isExpanded {
                ForEach(options) { option in
                    optionButton(option)
                        .transition(optionTransition)
                }
            } else {
                Button {
                    withAnimation(expansionAnimation) {
                        isExpanded = true
                    }
                } label: {
                    icon(selection)
                        .font(.system(size: PlayerStyles.smallerIconSize))
                        .foregroundStyle(accentColor)
                }
                .buttonStyle(BounceButtonStyle())
                .accessibilityLabel(accessibilityLabel(selection))
                .transition(optionTransition)
            }
        }
        .padding(.horizontal, PlayerStyles.pillEdgePadding)
        .padding(.vertical, PlayerStyles.pillVerticalPadding)
        .background(glassPillBackground())
        .animation(expansionAnimation, value: isExpanded)
    }

    private func optionButton(_ option: Option) -> some View {
        Button {
            withAnimation(expansionAnimation) {
                selection = option
                isExpanded = false
            }
        } label: {
            icon(option)
                .font(.system(size: PlayerStyles.smallerIconSize))
                .foregroundStyle(option == selection ? accentColor : .secondary)
        }
        .buttonStyle(BounceButtonStyle())
        .accessibilityLabel(accessibilityLabel(option))
        .accessibilityAddTraits(option == selection ? .isSelected : [])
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
