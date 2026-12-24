import SwiftUI

enum FileBrowserStyles {
    static let rowVerticalPadding: CGFloat = 8
    static let rowHorizontalPadding: CGFloat = 16
    static let folderIconSize: CGFloat = 24
    static let fileIconSize: CGFloat = 20
    static let actionButtonCornerRadius: CGFloat = 12
    static let actionButtonHorizontalPadding: CGFloat = 24
    static let actionButtonVerticalPadding: CGFloat = 12
    static let actionButtonFontSize: CGFloat = 17
    static let themeSwitcherBottomPadding: CGFloat = 12
    static let trackIndexWidth: CGFloat = 32
    static let darkActionColor = Color(red: 0.45, green: 0.78, blue: 1.0)
    static let rowSeparatorTint: Color = .primary.opacity(0.1)

    static func actionColor(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? darkActionColor : .accentColor
    }
}
