import SwiftUI
import MapKit

struct PinpointGlassSurface: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
        } else {
            content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
    }
}

struct PinpointAppearancePreview: View {
    let accent: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Appearance preview", systemImage: "paintpalette").font(.headline)
            HStack {
                Label("Selected location", systemImage: "mappin.circle.fill")
                Spacer()
                Image(systemName: "checkmark.shield.fill").foregroundStyle(.green)
            }
            .foregroundStyle(accent)
            Text("Set location").font(.headline).frame(maxWidth: .infinity)
                .padding(10).background(accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(accent)
        }.padding(14).modifier(PinpointGlassSurface())
        .accessibilityElement(children: .combine)
    }
}

struct PinpointMapLayerControls: View {
    @AppStorage("pinpointMapStyle") private var style = "Standard"
    @AppStorage("pinpointTraffic") private var traffic = false
    @AppStorage("pinpointPOI") private var points = true
    var body: some View {
        Menu {
            Picker("Map style", selection: $style) {
                ForEach(["Standard", "Satellite", "Hybrid"], id: \.self) { Text($0) }
            }
            Toggle("Traffic", isOn: $traffic)
            Toggle("Points of interest", isOn: $points)
        } label: {
            Image(systemName: "square.3.layers.3d").font(.title3.weight(.semibold))
                .frame(width: 46, height: 46).modifier(PinpointGlassSurface())
        }.accessibilityLabel("Map layers")
    }
}

struct PinpointPanelPreferences: View {
    @AppStorage("pinpointPanelLayout") private var layout = "Standard"
    var body: some View {
        Picker("Control panel", selection: $layout) {
            ForEach(["Compact", "Standard", "Expanded"], id: \.self) { Text($0) }
        }
    }
}
