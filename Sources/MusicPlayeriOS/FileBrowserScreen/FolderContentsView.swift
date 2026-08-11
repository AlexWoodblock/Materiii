import SwiftUI

struct FolderContentsView: View {
    let viewModel: FileBrowserViewModel
    let folderName: String

    var body: some View {
        // TODOWDB: GENERATED: will be implemented in Step 2
        Text(folderName)
            .navigationTitle(folderName)
    }
}
