import Core
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Main View

struct ImportFlowView: View {
    @Environment(ImportViewModel.self)
    private var viewModel

    @State private var showingPicker = false
    @State private var showingFolderNameAlert = false
    @State private var showingDestinationSheet = false
    @State private var folderName = ""

    @State private var pickedFolderURL: URL?

    private static let utTypes: [UTType] = [.folder, .zip] + SystemTypeResolver.supportedExtensions.compactMap {
        UTType(filenameExtension: $0)
    }

    private var isImportFinished: Bool {
        if case .completed = viewModel.state {
            return true
        }
        if case .failed = viewModel.state {
            return true
        }
        return false
    }

    private var resultAlertBinding: Binding<Bool> {
        Binding(
            get: { isImportFinished },
            set: {
                if !$0 {
                    if let url = pickedFolderURL {
                        url.stopAccessingSecurityScopedResource()
                        pickedFolderURL = nil
                    }
                    viewModel.hide()
                }
            }
        )
    }

    var body: some View {
        ZStack {
            Color.clear

            if case let .importing(progress, _) = viewModel.state {
                ImportingOverlay(progress: progress)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    switch viewModel.state {
                    case .importing:
                        break
                    default:
                        showingPicker = true
                    }
                } label: {
                    Image(systemName: SystemImages.plus)
                        .foregroundStyle(Color.accentColor)
                }

                #if DEBUG
                Button { viewModel.startTestImport() } label: {
                    Image(systemName: SystemImages.flask)
                        .foregroundStyle(Color.accentColor)
                }
                #endif
            }
        }
        .alert(
            viewModel.state.isCompleted
                ? String(localized: .alertTitleSuccess)
                : String(localized: .alertTitleError),
            isPresented: resultAlertBinding
        ) {
            Button(String(localized: .alertButtonOk)) {
                if let url = pickedFolderURL {
                    url.stopAccessingSecurityScopedResource()
                    pickedFolderURL = nil
                }
                viewModel.hide()
            }
        } message: {
            switch viewModel.state {
            case let .completed(result):
                if result.skippedCount > 0 {
                    Text(String(
                        localized: .importCompletedWithSkipped(
                            result.importedCount,
                            result.skippedCount
                        )
                    ))
                } else {
                    Text(String(localized: .importCompleted(result.importedCount)))
                }
            case let .failed(error):
                Text(String(localized: .importFailed(error.localizedDescription)))
            default:
                Text("")
            }
        }
        .alert(String(localized: .importFolderNamePrompt), isPresented: $showingFolderNameAlert) {
            TextField(String(localized: .importFolderNamePrompt), text: $folderName)
            Button(String(localized: .importSave)) {
                if case let .pickingFolderName(_, folderURL) = viewModel.state {
                    viewModel.confirmFolderImport(name: folderName, folderURL: folderURL)
                }
            }
            Button(String(localized: .alertButtonCancel), role: .cancel) {
                if let url = pickedFolderURL {
                    url.stopAccessingSecurityScopedResource()
                    pickedFolderURL = nil
                }
                viewModel.hide()
            }
        }
        .fileImporter(
            isPresented: $showingPicker,
            allowedContentTypes: Self.utTypes,
            allowsMultipleSelection: true
        ) {
            handlePicked($0)
        }
        .sheet(isPresented: $showingDestinationSheet) {
            DestinationPickerView(
                viewModel: viewModel,
                folderName: $folderName,
                showingFolderNameAlert: $showingFolderNameAlert,
                showingDestinationSheet: $showingDestinationSheet
            )
            .onAppear { viewModel.loadExistingFolders() }
        }
    }

    private func handlePicked(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard !urls.isEmpty else { return }
            let zipURLs = urls.filter { $0.pathExtension.lowercased() == "zip" }
            if !zipURLs.isEmpty {
                viewModel.startZipImport(zipURLs)
                return
            }
            if urls.count == 1, let url = urls.first, url.hasDirectoryPath {
                _ = url.startAccessingSecurityScopedResource()
                pickedFolderURL = url
                viewModel.startFolderImport(folderURL: url)
                if case let .pickingFolderName(name, _) = viewModel.state {
                    folderName = name
                    showingFolderNameAlert = true
                }
            } else {
                viewModel.startFileImport(fileURLs: urls)
                switch viewModel.state {
                case let .pickingFolderName(name, _):
                    folderName = name
                    showingFolderNameAlert = true
                case .pickingDestination:
                    showingDestinationSheet = true
                default:
                    break
                }
            }
        case .failure:
            break
        }
    }
}

// MARK: - Importing Overlay

private struct ImportingOverlay: View {
    let progress: Double

    var body: some View {
        PlayerStyles.overlayColor.opacity(ImportStyles.overlayOpacity)
            .ignoresSafeArea()
            .overlay(
                VStack(spacing: ImportStyles.interSectionSpacing) {
                    ProgressView(value: progress, total: 1.0)
                        .progressViewStyle(.linear)
                        .frame(width: ImportStyles.progressViewWidth)
                        .tint(PlayerStyles.overlayContentColor)
                    Text(String(localized: .importTitle))
                        .font(.caption)
                        .foregroundColor(PlayerStyles.overlayContentColor)
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: ImportStyles.sheetCornerRadius))
            )
    }
}

// MARK: - Destination Picker

private struct DestinationPickerView: View {
    let viewModel: ImportViewModel
    @Binding var folderName: String
    @Binding var showingFolderNameAlert: Bool
    @Binding var showingDestinationSheet: Bool

    var body: some View {
        NavigationStack {
            List {
                Button(String(localized: .importNewFolder)) {
                    folderName = ""
                    showingFolderNameAlert = true
                    showingDestinationSheet = false
                }
                .font(.body)

                ForEach(viewModel.existingFolderNames, id: \.self) { name in
                    Button(name) {
                        if case let .pickingDestination(fileURL) = viewModel.state {
                            viewModel.confirmFileImport(urls: [fileURL], to: name)
                            showingDestinationSheet = false
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle(String(localized: .importTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: .alertButtonOk)) {
                        viewModel.hide()
                        showingDestinationSheet = false
                    }
                }
            }
        }
    }
}
