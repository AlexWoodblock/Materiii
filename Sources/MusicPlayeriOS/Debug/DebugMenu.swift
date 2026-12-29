import Core
import SwiftUI

#if DEBUG
private enum DebugPlaybackRate: Double, CaseIterable, Identifiable {
    case half = 0.5
    case normal = 1
    case double = 2
    case quadruple = 4

    var id: Double {
        rawValue
    }

    var title: String {
        switch self {
        case .half:
            String(localized: .debugPlaybackRateHalf)
        case .normal:
            String(localized: .debugPlaybackRateNormal)
        case .double:
            String(localized: .debugPlaybackRateDouble)
        case .quadruple:
            String(localized: .debugPlaybackRateQuadruple)
        }
    }
}

private struct DebugMenuContent: View {
    let importViewModel: ImportViewModel
    let playerViewModel: PlayerViewModel

    var body: some View {
        Menu(String(localized: .debugMenuUi)) {
            Button(String(localized: .debugRunImportAnimationSlowly)) {
                importViewModel.runImportAnimationSlowly()
            }
        }

        Menu(String(localized: .debugMenuPlaybackRate)) {
            ForEach(DebugPlaybackRate.allCases) { rate in
                Button {
                    Task { await playerViewModel.setPlaybackRate(rate.rawValue) }
                } label: {
                    if playerViewModel.playbackRate == rate.rawValue {
                        Label(rate.title, systemImage: SystemImages.checkmark)
                    } else {
                        Text(rate.title)
                    }
                }
            }
        }
    }
}
#endif

extension View {
    func debugMenu(importViewModel: ImportViewModel, playerViewModel: PlayerViewModel) -> some View {
        #if DEBUG
        contextMenu {
            DebugMenuContent(importViewModel: importViewModel, playerViewModel: playerViewModel)
        }
        #else
        self
        #endif
    }
}
