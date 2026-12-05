import MapKit
import SwiftUI

@MainActor
struct DriveModeView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("pinpointHaptics") private var haptics = true
    let initial: SelectedCoordinate
    let favorites: [PinpointPlace]
    var walking = false
    @AppStorage("pinpointSavedRoutes") private var savedData = Data()
    @State private var stops: [SelectedCoordinate] = []
    @State private var savePresented = false
    @State private var routeName = ""
    private var saved: [PinpointSavedRoute] {
        (try? JSONDecoder().decode([PinpointSavedRoute].self, from: savedData)) ?? []
    }

    private func store(_ routes: [PinpointSavedRoute]) {
        guard savedData.isEmpty || (try? JSONDecoder().decode([PinpointSavedRoute].self, from: savedData)) != nil,
              let encoded = try? JSONEncoder().encode(routes) else {
            error = "Saved routes could not be updated."
            return
        }
        savedData = encoded
    }
    @State private var previewOrigin: SelectedCoordinate?
    @State private var previewID = UUID()
    @State private var speed = 60.0
    @State private var variation = 0.0
    @State private var routes: [MKRoute] = []
    @State private var calculating = false
    @State private var starting = false
    @State private var error: String?

    var body: some View {
        Form {
            Section("Starting location") {
                if let origin = model.simulatedCoordinate { Text(String(format: "%.5f, %.5f", origin.latitude, origin.longitude)) }
                else { Text("Movement will start from your selected map pin.").font(.caption) }
            }
            Section("Stops") {
                if stops.isEmpty {
                    ContentUnavailableView("No stops", systemImage: "point.topleft.down.to.point.bottomright.curvepath", description: Text("Add stops in the order you want to visit them."))
                }
                ForEach(stops.indices, id: \.self) { index in
                    Text("\(index + 1). " + String(format: "%.5f, %.5f", stops[index].latitude, stops[index].longitude))
                        .font(.caption.monospacedDigit())
                }
                .onDelete { stops.remove(atOffsets: $0) }
                .onMove { stops.move(fromOffsets: $0, toOffset: $1) }
                NavigationLink {
                    FavoriteMapPicker(initial: stops.last ?? initial, destinationOnly: true) { coordinate, _ in
                        stops.append(coordinate)
                    }
                } label: { Label("Add stop from map", systemImage: "map") }
                Menu("Add favorite stop") {
                    ForEach(favorites) { place in
                        Button(place.name) { stops.append(place.coordinate) }
                    }
                }.disabled(favorites.isEmpty)
            }.disabled(calculating || starting || model.routeRunning)
            Section("Saved routes") {
                let matching = saved.filter { $0.walking == walking }
                ForEach(matching) { item in
                    Button(item.name) {
                        stops = item.stops
                        speed = item.speed
                        variation = item.variation
                    }
                }.onDelete { offsets in
                    let ids = Set(offsets.map { matching[$0].id })
                    store(saved.filter { !ids.contains($0.id) })
                }
                Button("Save current route") {
                    routeName = ""
                    savePresented = true
                }.disabled(stops.isEmpty)
            }.disabled(calculating || starting || model.routeRunning)
            Section("Speed") {
                LabeledContent("Target speed", value: String(format: "%.0f mph · %.0f km/h", speed / 1.609344, speed))
                Slider(value: $speed, in: walking ? 1...10 : 10...120, step: 1)
                if !walking {
                LabeledContent("Test speed variation", value: String(format: "±%.0f mph · ±%.0f km/h", variation / 1.609344, variation))
                Slider(value: $variation, in: 0...20, step: 1)
                Text("Optional randomized speed changes for movement testing. Zero uses constant speed.").font(.caption)
                }
            }.disabled(model.routeRunning)
            Section("Route preview") {
                if !routes.isEmpty {
                    let line = AppModel.combinedPolyline(routes)
                    let distance = routes.reduce(0) { $0 + $1.distance }
                    Map(initialPosition: .rect(line.boundingMapRect)) {
                        MapPolyline(line).stroke(Color.accentColor, lineWidth: 5)
                    }.frame(height: 240).id(previewID)
                    LabeledContent("Distance", value: String(format: "%.1f mi · %.1f km", distance / 1609.344, distance / 1000))
                    LabeledContent("Estimated duration", value: String(format: "%.0f min", distance / (speed / 3.6) / 60))
                }
                Button(calculating ? "Calculating…" : "Preview route") { preview() }
                    .disabled(calculating || starting || stops.isEmpty || model.routeRunning)
                if let error { Text(error).foregroundStyle(.red).font(.caption) }
            }
            Section {
                if model.routeRunning {
                    ProgressView(value: model.routeProgress)
                    Button(model.routePaused ? "Resume" : "Pause") { model.routePaused.toggle() }
                    Button("Stop movement", role: .destructive) { model.cancelRoute() }
                } else {
                    Button {
                        startMovement()
                    } label: { Label(starting ? "Starting route…" : (walking ? "Start walk" : "Start drive"), systemImage: walking ? "figure.walk" : "car.fill").frame(maxWidth: .infinity).contentShape(Rectangle()) }
                    .buttonStyle(.borderedProminent)
                    .sensoryFeedback(.selection, trigger: starting) { _, newValue in haptics && newValue }
                    .disabled(stops.isEmpty || calculating || starting)
                }
                
                Text("For location testing. Keep the app active for reliable updates.").font(.caption)
            }
        }.navigationTitle(walking ? "Walk Mode" : "Drive Mode")
        .toolbar { EditButton() }
        .alert("Save route", isPresented: $savePresented) {
            TextField("Route name", text: $routeName)
            Button("Save") {
                let name = routeName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                store(saved + [PinpointSavedRoute(name: name, stops: stops, walking: walking, speed: speed, variation: variation)])
            }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: stops) { _, _ in routes = [] }
        .onAppear { if walking && speed > 10 { speed = 5 } }
        .onChange(of: model.simulatedCoordinate) { _, _ in if !model.routeRunning && !starting { routes = [] } }
    }

    private func startMovement() {
        guard !stops.isEmpty, !starting else { return }
        starting = true
        error = nil
        Task { @MainActor in
            defer { starting = false }
            guard !model.isChangingSimulation, !model.areLocationWritesPausedForCellularHandoff else {
                error = "Location updates are busy or paused. Try again when ready."
                return
            }
            if model.simulatedCoordinate == nil {
                if CellularPathMonitor.shared.activeConnection == .cellular {
                    model.beginAdaptiveLaunch(at: initial)
                    error = "After mobile data setup, tap Start again to begin the route."
                    return
                }
                await model.startSimulation(at: initial)
            }
            guard let origin = model.simulatedCoordinate else {
                error = "Could not establish the starting location. Check connection diagnostics."
                return
            }
            model.beginRoute(to: stops, walking: walking, speed: speed, testVariation: walking ? 0 : variation, previewedRoutes: previewOrigin == origin ? routes : [])
            if !model.routeRunning { error = "Movement could not start. Check connection diagnostics." }
        }
    }

    private func preview() {
        guard !stops.isEmpty else { return }
        let origin = model.simulatedCoordinate ?? initial
        calculating = true
        error = nil
        routes = []
        Task { @MainActor in
            defer { calculating = false }
            do {
                routes = try await AppModel.resolveRoute(from: origin, through: stops, walking: walking)
                previewOrigin = origin
                previewID = UUID()
            } catch { self.error = error.localizedDescription }
        }
    }
}

private struct PinpointSavedRoute: Codable, Identifiable {
    var id = UUID()
    let name: String
    let stops: [SelectedCoordinate]
    let walking: Bool
    let speed: Double
    let variation: Double
}
