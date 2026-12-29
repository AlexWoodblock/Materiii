import SwiftUI

#if DEBUG
private struct DebugMenuContent: View {
    let importViewModel: ImportViewModel

    var body: some View {
        Menu(String(localized: .debugMenuUi)) {
            Button(String(localized: .debugRunImportAnimationSlowly)) {
                importViewModel.runImportAnimationSlowly()
            }
        }
    }
}
#endif

extension View {
    func debugMenu(importViewModel: ImportViewModel) -> some View {
        #if DEBUG
        contextMenu {
            DebugMenuContent(importViewModel: importViewModel)
        }
        #else
        self
        #endif
    }
}
