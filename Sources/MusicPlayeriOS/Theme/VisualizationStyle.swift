import Core
import SwiftUI

enum VisualizationStyle: String, CaseIterable, Identifiable {
    case histogramOnlyReducedEnergy
    case histogramOnly
    case histogramWithBackground

    static let storageKey = "visualizationStyle"

    var id: String {
        rawValue
    }

    var showsBackgroundWaves: Bool {
        self == .histogramWithBackground
    }

    var usesReducedEnergy: Bool {
        self == .histogramOnlyReducedEnergy
    }

    var accessibilityLabel: String {
        switch self {
        case .histogramOnlyReducedEnergy:
            String(localized: .visualizationHistogramOnlyReducedEnergy)
        case .histogramOnly:
            String(localized: .visualizationHistogramOnly)
        case .histogramWithBackground:
            String(localized: .visualizationHistogramWithBackground)
        }
    }
}

struct VisualizationStyleIcon: View {
    let style: VisualizationStyle

    var body: some View {
        ZStack {
            switch style {
            case .histogramOnlyReducedEnergy:
                Image(systemName: SystemImages.chartBar)
            case .histogramOnly:
                Image(systemName: SystemImages.chartBarFill)
            case .histogramWithBackground:
                Image(systemName: SystemImages.waterWaves)
                    .font(.system(size: PlayerStyles.visualizationBackgroundIconSize))
                    .offset(y: PlayerStyles.visualizationBackgroundIconOffsetY)
                Image(systemName: SystemImages.chartBarFill)
                    .font(.system(size: PlayerStyles.visualizationHistogramIconSize))
                    .offset(y: PlayerStyles.visualizationHistogramIconOffsetY)
            }
        }
        .frame(width: PlayerStyles.smallerIconSize, height: PlayerStyles.smallerIconSize)
    }
}
