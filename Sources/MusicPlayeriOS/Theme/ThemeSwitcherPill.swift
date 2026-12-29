import SwiftUI

struct ThemeSwitcherPill: View {
    @AppStorage(AppTheme.storageKey)
    private var selectedThemeRawValue = AppTheme.system.rawValue

    private var selectedTheme: Binding<AppTheme> {
        Binding(
            get: { AppTheme(rawValue: selectedThemeRawValue) ?? .system },
            set: { selectedThemeRawValue = $0.rawValue }
        )
    }

    var body: some View {
        ExpandableOptionPill(
            options: AppTheme.allCases,
            selection: selectedTheme,
            accessibilityLabel: { $0.accessibilityLabel },
            icon: { theme in
                Image(systemName: theme.systemImage)
            }
        )
    }
}
