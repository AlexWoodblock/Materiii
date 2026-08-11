import Core
import SwiftUI

struct FileBrowserView: View {
    @State private var viewModel: FileBrowserViewModel

    @Environment(\.dismiss)
    private var dismiss

    init(playerViewModel: PlayerViewModel) {
        _viewModel = State(initialValue: FileBrowserViewModel(playerViewModel: playerViewModel))
    }

    var body: some View {
        NavigationStack {
            List {
                // TODOWDB: GENERATED: folder list
            }
            .listStyle(.plain)
            .navigationTitle(String(localized: "filebrowser.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: SystemImages.xmark)
                            .font(.body.weight(.semibold))
                    }
                }
            }
        }
    }
}
