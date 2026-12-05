import MapKit

extension AppModel {
    static func resolveRoute(from origin: SelectedCoordinate, through stops: [SelectedCoordinate], walking: Bool) async throws -> [MKRoute] {
        var routes: [MKRoute] = []
        var departure = origin
        for stop in stops where stop != departure {
            try Task.checkCancellation()
            let request = MKDirections.Request()
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: departure.coreLocationCoordinate))
            request.destination = MKMapItem(placemark: MKPlacemark(coordinate: stop.coreLocationCoordinate))
            request.transportType = walking ? .walking : .automobile
            guard let route = try await MKDirections(request: request).calculate().routes.first,
                  route.polyline.pointCount > 1 else {
                throw RouteDirectionsError.unreachableStop
            }
            routes.append(route)
            departure = stop
        }
        guard !routes.isEmpty else { throw RouteDirectionsError.unreachableStop }
        return routes
    }

    static func combinedPolyline(_ routes: [MKRoute]) -> MKPolyline {
        let coordinates = routes.flatMap { route in
            let points = route.polyline.points()
            return (0..<route.polyline.pointCount).map { points[$0].coordinate }
        }
        return MKPolyline(coordinates: coordinates, count: coordinates.count)
    }
}

private enum RouteDirectionsError: LocalizedError {
    case unreachableStop

    var errorDescription: String? {
        "No mapped route was found. Check that every stop is reachable in this travel mode."
    }
}
