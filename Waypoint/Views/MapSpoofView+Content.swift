import MapKit
import SwiftUI

extension MapSpoofView {
    private var canReconnect: Bool {
        let connection = pathMonitor.activeConnection
        return (connection == .wifi || connection == .cellular) && !model.isChangingSimulation
            && !model.isPreparing && !model.isCellularLaunchRunning
    }

    private var baseContent: some View {
        ZStack(alignment: .top) {
            map
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 9) {
                if let event = displayedEvent {
                    eventBanner(event)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                if let active = model.simulatedCoordinate {
                    activeBanner(active)
                        .transition(.opacity)
                } else if let coordinate = model.recoveryCoordinate {
                    Button { model.beginAdaptiveLaunch(at: coordinate) } label: {
                        Label("Reconnect last location", systemImage: "arrow.clockwise")
                            .padding(12).modifier(PinpointGlassSurface())
                    }.disabled(!canReconnect)
                }
            }
            .padding(.top, 8)
            .padding(.horizontal)
            VStack { Spacer(); HStack { Spacer(); PinpointMapLayerControls() }; Spacer() }.padding(.trailing, 12)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if model.routeRunning { RouteDashboard().environmentObject(model) }
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                        controlsCollapsed.toggle()
                    }
                } label: {
                    Label(controlsCollapsed ? "Show controls" : "Hide controls", systemImage: controlsCollapsed ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold)).frame(maxWidth: .infinity).padding(8)
                }.background(.ultraThinMaterial)
                if !controlsCollapsed || model.isCellularHandoffInProgress || model.isCellularLaunchRunning || model.areLocationWritesPausedForCellularHandoff {
                    controls
                } else if model.simulatedCoordinate != nil {
                    Button("Restore real location", role: .destructive) { Task { await model.stopSimulation() } }
                        .disabled(model.isChangingSimulation).padding(8)
                }
                Divider()
                homeShortcuts
            }
        }
        .onChange(of: panelLayout) { _, _ in controlsCollapsed = false }
        .navigationTitle("Pinpoint")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { toolsPresented = true } label: { Image(systemName: "slider.horizontal.3").fontWeight(.semibold) }
                    .accessibilityLabel("Pinpoint settings")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    model.isSetupPresented = true
                } label: {
                    Image(systemName: model.isReady ? "checkmark.shield.fill" : "exclamationmark.shield")
                        .foregroundStyle(model.isReady ? Color.green : Color.orange)
                }
                .accessibilityLabel("Device setup")
            }
        }
        .sheet(isPresented: $toolsPresented) { pinpointTools.tint(interfaceAccent).accentColor(interfaceAccent) }
        .sheet(isPresented: $model.isCellularStartPresented) {
            CellularStartView()
                .environmentObject(model)
                .tint(interfaceAccent)
                .accentColor(interfaceAccent)
        }
    }

    var searchAwareContent: some View {
        baseContent
        .searchable(
            text: $searchText,
            isPresented: $isSearchPresented,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search a place or address"
        )
        .searchSuggestions {
            searchSuggestions
        }
        .onSubmit(of: .search) {
            searchSubmittedText()
        }
        .onChange(of: searchText) { _, query in
            guard isSearchPresented else { return }

            if isSearching {
                searchTask?.cancel()
                placeSearch.cancelAll()
                searchOperationID = nil
                isSearching = false
            }
            placeSearch.update(query: query, region: visibleRegion)
        }
        .onChange(of: isSearchPresented) { _, presented in
            if presented {
                placeSearch.update(query: searchText, region: visibleRegion)
            } else {
                placeSearch.clearSuggestions()
            }
        }
        .confirmationDialog(
            "Switch this spoof to cellular?",
            isPresented: $isCellularHandoffConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Prepare cellular handoff") {
                model.armCellularHandoff()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("LocalDevVPN must still be connected, Airplane Mode must be ON, and Wi-Fi must be OFF. After tapping Prepare, wait until Pinpoint says “Turn Airplane Mode off now”, then switch it off in Control Center while keeping Wi-Fi off.")
        }
        .confirmationDialog(
            "Resume location updates?",
            isPresented: $isKeepaliveResumeConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Resume keepalive") {
                model.resumeSimulationAfterHandoffFailure()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Before resuming, enable Airplane Mode again with Wi-Fi off, or connect to a Wi-Fi network. Resuming while cellular is the only active interface can end the developer session.")
        }
    }

    private var favoritesMenu: some View {
        Menu {
            Button {
                var items = savedCoordinates
                if !items.contains(selection) {
                    items.append(selection)
                    if let data = try? JSONEncoder().encode(items) { favoritesData = data }
                }
            } label: {
                Label("Save selected location", systemImage: "star")
            }
            ForEach(Array(savedCoordinates.enumerated()), id: \.offset) { entry in
                Button(String(format: "%.5f, %.5f", entry.element.latitude, entry.element.longitude)) {
                    select(entry.element.coreLocationCoordinate)
                    cameraPosition = .region(MKCoordinateRegion(center: entry.element.coreLocationCoordinate, latitudinalMeters: 2000, longitudinalMeters: 2000))
                }
            }
            if !savedCoordinates.isEmpty {
                Button("Clear favorites", role: .destructive) { favoritesData = Data() }
            }
        } label: {
            Image(systemName: "star.circle")
        }
        .accessibilityLabel("Saved locations")
        .disabled(model.isCellularHandoffInProgress || model.isCellularLaunchRunning)
    }

    private var savedCoordinates: [SelectedCoordinate] {
        (try? JSONDecoder().decode([SelectedCoordinate].self, from: favoritesData)) ?? []
    }

    private var searchSuggestions: some View {
        Group {
            if placeSearch.isCompleting && placeSearch.suggestions.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Finding places…")
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(placeSearch.suggestions) { suggestion in
                Button {
                    selectSuggestion(suggestion)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundStyle(interfaceAccent)
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(suggestion.title)
                                .foregroundStyle(.primary)

                            if !suggestion.subtitle.isEmpty {
                                Text(suggestion.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(model.isCellularHandoffInProgress)
            }

            if placeSearch.completionFailed,
               !searchText.isEmpty,
               placeSearch.suggestions.isEmpty {
                Label("Suggestions temporarily unavailable", systemImage: "wifi.exclamationmark")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var map: some View {
        MapReader { proxy in
            Map(position: $cameraPosition, interactionModes: .all) {
                if model.routeRunning, let line = model.activeRouteLine { MapPolyline(line).stroke(interfaceAccent, lineWidth: 5) }
                if let active = model.simulatedCoordinate,
                   active != selection || model.routeRunning {
                    Marker(model.routeRunning ? "Route position" : "Active location", coordinate: active.coreLocationCoordinate)
                        .tint(interfaceAccent)
                }

                if showFavoriteMarkers && visibleRegion.span.latitudeDelta < 2 {
                    ForEach((try? JSONDecoder().decode([PinpointPlace].self, from: namedFavoritesData)) ?? []) { place in
                        Annotation(place.name, coordinate: place.coordinate.coreLocationCoordinate) {
                            Button { select(place.coordinate.coreLocationCoordinate) } label: {
                                Image(systemName: place.markerSymbol ?? "star.circle.fill").font(.title2).foregroundStyle(PinpointAppearance.color(place.markerColor ?? "Yellow"))
                                    .background(.white, in: Circle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Annotation("Selected location", coordinate: selection.coreLocationCoordinate, anchor: .bottom) {
                    draggablePin(proxy: proxy)
                }
            }
            .mapStyle(pinpointMapStyle)
            .mapControls {
                MapCompass()
                MapScaleView()
                MapPitchToggle()
                MapUserLocationButton()
            }
            .coordinateSpace(name: "WaypointMap")
            .onTapGesture { point in
                guard let coordinate = proxy.convert(point, from: .local) else { return }
                select(coordinate)
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                visibleRegion = context.region
                placeSearch.update(region: context.region)
            }
        }
    }

    private func draggablePin(proxy: MapProxy) -> some View {
        ZStack {
            Circle()
                .fill(.white)
                .frame(width: 46, height: 46)
                .shadow(color: .black.opacity(0.22), radius: 7, y: 3)

            Image(systemName: "mappin.circle.fill")
                .font(.system(size: 36))
                .symbolRenderingMode(.palette)
                .foregroundStyle(interfaceAccent, .white)
        }
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("WaypointMap"))
                .onChanged { value in
                    guard let coordinate = proxy.convert(value.location, from: .named("WaypointMap")) else { return }
                    select(coordinate)
                }
        )
        .accessibilityLabel("Selected location pin")
        .accessibilityHint("Drag to choose a simulated location")
    }
}
