import Core
import MetadataDB
import SwiftUI

struct FileBrowserView: View {
    @State private var viewModel: FileBrowserViewModel

    @Environment(\.dismiss)
    private var dismiss

    init(playerViewModel: PlayerViewModel, metadataCache: MetadataCache) {
        _viewModel = State(initialValue: FileBrowserViewModel(
            playerViewModel: playerViewModel,
            metadataCache: metadataCache
        ))
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading {
                    ProgressView()
                } else if let error = viewModel.errorMessage {
                    ContentUnavailableView(
                        String(localized: "filebrowser.error"),
                        systemImage: SystemImages.exclamationmarkCircle,
                        description: Text(error)
                    )
                } else if viewModel.folders.isEmpty {
                    ContentUnavailableView(
                        String(localized: "filebrowser.empty"),
                        systemImage: SystemImages.musicNoteList,
                        description: Text(String(localized: "filebrowser.emptyDescription"))
                    )
                } else {
                    List(viewModel.folders, id: \.self) { folder in
                        NavigationLink(value: folder) {
                            HStack {
                                Image(systemName: SystemImages.musicNoteList)
                                    .frame(width: FileBrowserStyles.folderIconSize)
                                    .foregroundStyle(Color.accentColor)
                                Text(folder)
                                    .padding(.vertical, FileBrowserStyles.rowVerticalPadding)
                            }
                        }
                    }
                    .navigationDestination(for: String.self) { folder in
                        FolderContentsView(
                            viewModel: viewModel,
                            folderName: folder
                        )
                    }
                }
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
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
            .task {
                await viewModel.loadFolders()
            }
        }
    }
}
