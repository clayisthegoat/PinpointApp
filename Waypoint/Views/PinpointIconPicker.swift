import SwiftUI
import UIKit

struct PinpointIconPicker: View {
    @State private var currentIcon = UIApplication.shared.alternateIconName ?? "Original"
    @State private var errorMessage: String?
    @State private var changing = false

    var body: some View {
        if UIApplication.shared.supportsAlternateIcons {
            Menu {
                ForEach(["Original", "Graphite", "Sunset"], id: \.self) { icon in
                    Button {
                        Task { await select(icon) }
                    } label: {
                        if icon == currentIcon { Label(icon, systemImage: "checkmark") }
                        else { Text(icon) }
                    }
                }
            } label: {
                LabeledContent("App icon", value: currentIcon)
            }
            .disabled(changing)
            if let errorMessage { Text(errorMessage).font(.caption).foregroundStyle(.secondary) }
        }
    }

    @MainActor
    private func select(_ icon: String) async {
        guard !changing, currentIcon != icon else { return }
        changing = true
        defer { changing = false }
        do {
            try await UIApplication.shared.setAlternateIconName(icon == "Original" ? nil : icon)
            currentIcon = UIApplication.shared.alternateIconName ?? "Original"
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
