import Core
import MetadataDB
import SwiftUI

// TODODWB: fix it hanging first time after launch
struct FileBrowserView: View {
    @State private var viewModel: FileBrowserViewModel
    @State private var searchText = ""
    let onDismiss: () -> Void

    init(
        trackFactory: QueueTrackFactory,
        metadataCache: MetadataCache,
        onDismiss: @escaping () -> Void,
        onStartPlayback: @escaping ([QueueTrack], Bool, Int, String) async -> Void
    ) {
        let vm = FileBrowserViewModel(metadataCache: metadataCache, trackFactory: trackFactory)
        vm.onStartPlayback = onStartPlayback
        _viewModel = State(initialValue: vm)
        self.onDismiss = onDismiss
    }

    private var filteredFolders: [String] {
        let folders = viewModel.folders
        guard !searchText.isEmpty else { return folders }
        return folders.filter { $0.localizedCaseInsensitiveContains(searchText) }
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
                } else if filteredFolders.isEmpty {
                    ContentUnavailableView(
                        String(localized: "filebrowser.search.noResults"),
                        systemImage: SystemImages.magnifyingglass,
                        description: Text(String(localized: "filebrowser.search.noResultsDescription"))
                    )
                } else {
                    List(filteredFolders, id: \.self) { folder in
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
                            folderName: folder,
                            onDismiss: onDismiss
                        )
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle(String(localized: "filebrowser.title"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onDismiss()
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
