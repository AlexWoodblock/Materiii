import Core
import SwiftUI

struct DisclaimerView: View {
    @Environment(\.dismiss)
    private var dismiss

    @Environment(\.playerAccentColor)
    private var accentColor

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: DisclaimerStyles.sectionSpacing) {
                        Text(String(localized: .disclaimerIntro))
                        Text(String(localized: .disclaimerTrademarks))
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, DisclaimerStyles.rowVerticalPadding)
                }

                Section(String(localized: .disclaimerOpenSource)) {
                    ForEach(DisclaimerContent.components) { component in
                        NavigationLink {
                            DisclaimerDetailView(component: component)
                        } label: {
                            VStack(alignment: .leading, spacing: DisclaimerStyles.rowSpacing) {
                                Text(component.name)
                                    .font(.body)
                                Text(component.licenseName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, DisclaimerStyles.rowVerticalPadding)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .containerBackground(.clear, for: .navigation)
            .navigationTitle(String(localized: .disclaimerTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: SystemImages.xmark)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(accentColor)
                    }
                    .accessibilityLabel(String(localized: .disclaimerClose))
                }
            }
        }
    }
}

private struct DisclaimerDetailView: View {
    let component: DisclaimerComponent

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DisclaimerStyles.detailSectionSpacing) {
                VStack(alignment: .leading, spacing: DisclaimerStyles.rowSpacing) {
                    Text(component.name)
                        .font(.headline)
                    Text(component.copyright)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(component.licenseName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let sourceURL = component.sourceURL {
                    Link(destination: sourceURL) {
                        Label(String(localized: .disclaimerSourceCode), systemImage: SystemImages.link)
                            .font(.subheadline)
                    }
                }

                Text(component.licenseText)
                    .font(.footnote)
                    .textSelection(.enabled)
            }
            .padding(.horizontal, DisclaimerStyles.detailHorizontalPadding)
            .padding(.vertical, DisclaimerStyles.detailVerticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.clear)
        .containerBackground(.clear, for: .navigation)
        .navigationTitle(component.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
