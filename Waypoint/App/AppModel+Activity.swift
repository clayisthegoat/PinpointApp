import ActivityKit
import Foundation
import WidgetKit

extension AppModel {
    func refreshSimulationActivity() {
        let hasSession = simulatedCoordinate != nil
        let mode = routeRunning ? (routeWalking ? "Walking" : "Driving") : "Stationary"
        let status: String
        if areLocationWritesPausedForCellularHandoff { status = "Location writes paused" }
        else if recoveryCoordinate != nil { status = "Connection lost" }
        else if hasSession { status = "Location update confirmed" }
        else { status = "No active session" }

        let snapshot = PinpointWidgetStatus(active: hasSession, mode: mode, status: status,
            progress: routeRunning ? routeProgress : 0, confirmedAt: lastLocationWrite)
        let previous = PinpointWidgetStatus.read()
        if PinpointWidgetStatus.write(snapshot),
           previous?.status != status || previous?.mode != mode || previous?.active != hasSession {
            WidgetCenter.shared.reloadTimelines(ofKind: PinpointWidgetStatus.kind)
        }

        let enabled = UserDefaults.standard.object(forKey: "pinpointLiveActivity") as? Bool ?? true
        let active = hasSession && enabled && ActivityAuthorizationInfo().areActivitiesEnabled
        let state = PinpointSimulationAttributes.ContentState(status: status, mode: mode, progress: snapshot.progress)
        let content = ActivityContent(state: state, staleDate: snapshot.staleAfter)
        Task { @MainActor in
            let activities = Activity<PinpointSimulationAttributes>.activities
            if !active {
                for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
            } else if let activity = activities.first {
                await activity.update(content)
            } else {
                do {
                    _ = try Activity.request(attributes: PinpointSimulationAttributes(started: .now), content: content, pushType: nil)
                } catch {
                    PinpointLog.shared.add("Live Activity unavailable", severity: "Error")
                }
            }
        }
    }
}
