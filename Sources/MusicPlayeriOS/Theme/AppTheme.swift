import Core
import SwiftUI
import UIKit

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "appTheme"

    var id: String {
        rawValue
    }

    var userInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system:
            .unspecified
        case .light:
            .light
        case .dark:
            .dark
        }
    }

    var systemImage: String {
        switch self {
        case .system:
            SystemImages.circleLefthalfFilled
        case .light:
            SystemImages.sunMax
        case .dark:
            SystemImages.moon
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .system:
            String(localized: .themeSystem)
        case .light:
            String(localized: .themeLight)
        case .dark:
            String(localized: .themeDark)
        }
    }
}

extension Color {
    init(systemAccent color: SystemAccentColor) {
        self.init(red: color.red, green: color.green, blue: color.blue)
    }
}

extension EnvironmentValues {
    @Entry var playerAccentColor: Color = .init(systemAccent: SystemAccentPalette.defaultColor)
}
