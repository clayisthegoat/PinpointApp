import SwiftUI

struct PinpointUpdateView: View {
    @State private var updateStatus = ""
    @State private var checking = false
    private var installed: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    }

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Pinpoint", systemImage: "mappin.circle.fill").font(.title2.bold())
                    LabeledContent("Installed version", value: installed)
                    if let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                        LabeledContent("Build", value: build)
                    }
                }.padding(.vertical, 8)
            }
            Section("Latest stable release") {
                Button {
                    Task { await checkUpdates() }
                } label: {
                    Label(checking ? "Checking…" : "Check for updates", systemImage: "arrow.down.circle")
                }.disabled(checking)
                if checking { ProgressView().accessibilityLabel("Checking for updates") }
                if !updateStatus.isEmpty { Text(updateStatus).accessibilityAddTraits(.updatesFrequently) }
                Link("GitHub releases", destination: URL(string: "https://github.com/clayisthegoat/PinpointApp/releases")!)
            }
            NavigationLink("Full changelog") { PinpointChangelogView() }
        }.navigationTitle("Version & updates")
    }

    private func checkUpdates() async {
        checking = true
        defer { checking = false }
        do {
            let (data, response) = try await URLSession.shared.data(from: URL(string: "https://api.github.com/repos/clayisthegoat/PinpointApp/releases/latest")!)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { updateStatus = "GitHub request failed."; return }
            let release = try JSONDecoder().decode(Release.self, from: data)
            let latest = String(release.tag_name.dropFirst()).components(separatedBy: "-").first ?? ""
            let installed = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
            updateStatus = latest.compare(installed, options: .numeric) == .orderedDescending ? "Update available: " + latest : "No newer version found (" + latest + ")."
        } catch { updateStatus = error.localizedDescription }
    }
    private struct Release: Decodable { let tag_name: String }
}
