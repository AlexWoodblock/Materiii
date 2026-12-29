import Core
import Foundation
import Importing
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

private enum DebugMenuConstants {
    static let longPressDuration: TimeInterval = 0.5
}

private struct DebugMenuPresenter<Content: View>: View {
    let content: Content
    let importViewModel: ImportViewModel
    let playerViewModel: PlayerViewModel
    let libraryIndexer: MusicLibraryIndexer

    @State private var isPresented = false

    var body: some View {
        content
            .simultaneousGesture(
                LongPressGesture(minimumDuration: DebugMenuConstants.longPressDuration)
                    .onEnded { _ in
                        isPresented = true
                    }
            )
            .sheet(isPresented: $isPresented) {
                DebugMenuView(
                    importViewModel: importViewModel,
                    playerViewModel: playerViewModel,
                    libraryIndexer: libraryIndexer
                )
            }
    }
}

private struct DebugMenuView: View {
    @Environment(\.dismiss)
    private var dismiss

    let importViewModel: ImportViewModel
    let playerViewModel: PlayerViewModel
    let libraryIndexer: MusicLibraryIndexer

    var body: some View {
        NavigationStack {
            List {
                Section(String(localized: .debugMenuUi)) {
                    Button(String(localized: .debugRunImportAnimationSlowly)) {
                        importViewModel.runImportAnimationSlowly()
                        dismiss()
                    }
                }

                Section(String(localized: .debugMenuPlaybackRate)) {
                    ForEach(DebugPlaybackRate.allCases) { rate in
                        Button {
                            Task { await playerViewModel.setPlaybackRate(rate.rawValue) }
                            dismiss()
                        } label: {
                            HStack {
                                Text(rate.title)
                                Spacer()
                                if playerViewModel.playbackRate == rate.rawValue {
                                    Image(systemName: SystemImages.checkmark)
                                }
                            }
                        }
                    }
                }

                Section(String(localized: .debugMenuReindexing)) {
                    Button(String(localized: .debugReindexDropStaleEntries)) {
                        dismiss()
                        Task {
                            _ = try? await libraryIndexer.reindexMissingFiles(dropStaleEntries: true)
                        }
                    }
                    Button(String(localized: .debugReindexKeepStaleEntries)) {
                        dismiss()
                        Task {
                            _ = try? await libraryIndexer.reindexMissingFiles(dropStaleEntries: false)
                        }
                    }
                }
            }
            .navigationTitle(String(localized: .debugMenuTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: SystemImages.xmark)
                    }
                    .accessibilityLabel(String(localized: .debugMenuClose))
                }
            }
        }
    }
}
#endif

extension View {
    func debugMenu(
        importViewModel: ImportViewModel,
        playerViewModel: PlayerViewModel,
        libraryIndexer: MusicLibraryIndexer
    ) -> some View {
        #if DEBUG
        DebugMenuPresenter(
            content: self,
            importViewModel: importViewModel,
            playerViewModel: playerViewModel,
            libraryIndexer: libraryIndexer
        )
        #else
        self
        #endif
    }
}
