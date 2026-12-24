import Core
import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "appTheme"

    var id: String {
        rawValue
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            nil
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
