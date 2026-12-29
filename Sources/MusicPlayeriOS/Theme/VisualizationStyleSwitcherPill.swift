import SwiftUI

struct VisualizationStyleSwitcherPill: View {
    @AppStorage(VisualizationStyle.storageKey)
    private var selectedStyleRawValue = VisualizationStyle.histogramWithBackground.rawValue

    private var selectedStyle: Binding<VisualizationStyle> {
        Binding(
            get: { VisualizationStyle(rawValue: selectedStyleRawValue) ?? .histogramWithBackground },
            set: { selectedStyleRawValue = $0.rawValue }
        )
    }

    var body: some View {
        ExpandableOptionPill(
            options: VisualizationStyle.allCases,
            selection: selectedStyle,
            accessibilityLabel: { $0.accessibilityLabel },
            icon: { style in
                VisualizationStyleIcon(style: style)
            }
        )
    }
}
