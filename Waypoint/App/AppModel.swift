import Combine
import Foundation
import UIKit
import MapKit

@MainActor
final class AppModel: ObservableObject {
    @Published var activeRouteLine: MKPolyline?
    @Published var routeDistance = 0.0
    @Published var routeSpeed = 0.0
    @Published var routeStarted: Date?
    @Published var routeWalking = false
    @Published var routeRunning = false
    @Published var routePaused = false
    @Published var routeProgress = 0.0
    @Published var restoreDeadline: Date?
    var routeTask: Task<Void, Never>?
    var restoreTask: Task<Void, Never>?
    @Published var pairingState: SetupCheckState = .required
    @Published var tunnelState: SetupCheckState = .required
    @Published var developerImageState: SetupCheckState = .required
    @Published var isPreparing = false
    @Published var preparationMessage = ""
    @Published var simulatedCoordinate: SelectedCoordinate?
    @Published var isChangingSimulation = false
    @Published var lastLocationWrite: Date?
    @Published var recoveryCoordinate: SelectedCoordinate?
    @Published var simulationEvent: SimulationEvent?
    @Published var cellularHandoffState: CellularHandoffState = .idle
    @Published var cellularLaunchState: CellularLaunchState = .idle
    @Published var isLocalDevVPNInstalled = false
    @Published var isSideStoreAvailable = false
    @Published var disconnectAlertsEnabled = false
    @Published var disconnectAlertsDenied = false
    @Published var isUpdatingDisconnectAlerts = false
    @Published var alert: AppAlert?
    @Published var isSetupPresented = false
    @Published var isCellularStartPresented = false
    @Published var backgroundKeepAliveEnabled: Bool {
        didSet {
            UserDefaults.standard.set(backgroundKeepAliveEnabled, forKey: Self.keepAliveKey)
            if backgroundKeepAliveEnabled, simulatedCoordinate != nil {
                do {
                    try BackgroundKeepAlive.shared.start()
                } catch {
                    presentError(title: "Background Keepalive Unavailable", error: error)
                }
            } else if !backgroundKeepAliveEnabled {
                BackgroundKeepAlive.shared.stop()
            }
        }
    }

    // Implementation-only access is module-internal so responsibility extensions can share one state machine.
    let bridge = DeviceBridge()
    private let feedbackGenerator = UINotificationFeedbackGenerator()
    var resendTask: Task<Void, Never>?
    var cellularHandoffTask: Task<Void, Never>?
    var cellularHandoffOperationID: UUID?
    var cellularLaunchTask: Task<Void, Never>?
    var cellularLaunchOperationID: UUID?
    var pendingCellularCoordinate: SelectedCoordinate?
    var simulationSessionID: UUID?
    var isStoppingSimulation = false
    var isApplicationActive = true
    var didLeaveForLocalDevVPN = false
    var pendingLaunchRoute: GuidedLaunchRoute?
    var disconnectAlertsPreference = false
    var hasStoredDisconnectAlertsPreference = false
    var notificationSettingsOperationID: UUID?
    private static let keepAliveKey = "backgroundKeepAliveEnabled"
    static let disconnectAlertsKey = "disconnectAlertsEnabled"
    static let pairingCallbackScheme = "pinpoint-pairing-9a31f6d2"

    init() {
        if UserDefaults.standard.object(forKey: Self.keepAliveKey) == nil {
            UserDefaults.standard.set(true, forKey: Self.keepAliveKey)
        }
        backgroundKeepAliveEnabled = UserDefaults.standard.bool(forKey: Self.keepAliveKey)

        let storedDisconnectPreference = UserDefaults.standard.object(forKey: Self.disconnectAlertsKey)
        hasStoredDisconnectAlertsPreference = storedDisconnectPreference != nil
        disconnectAlertsPreference = storedDisconnectPreference as? Bool ?? false
        SimulationNotificationMonitor.shared.setAlertsEnabled(false)
    }

    var notificationWarningsEnabled: Bool {
        disconnectAlertsEnabled
    }

    var isReady: Bool {
        pairingState.isReady && tunnelState.isReady && developerImageState.isReady
    }

    var isCellularHandoffInProgress: Bool {
        cellularHandoffState.isInProgress
    }

    var areLocationWritesPausedForCellularHandoff: Bool {
        simulatedCoordinate != nil && cellularHandoffState.pausesLocationWrites
    }

    var canCancelCellularLaunch: Bool {
        cellularLaunchOperationID != nil && cellularLaunchState.canCancelSafely
    }

    var isCellularLaunchRunning: Bool {
        cellularLaunchOperationID != nil
    }

    var isLaunchingOnWiFi: Bool {
        pendingLaunchRoute == .wifi
    }

    var canReplacePairingForCellularLaunch: Bool {
        guard cellularLaunchOperationID != nil,
              simulatedCoordinate == nil,
              case .failed = cellularLaunchState else {
            return false
        }
        return true
    }


    func failCellularLaunch(_ message: String, operationID: UUID) {
        guard cellularLaunchOperationID == operationID else { return }
        cellularLaunchTask = nil
        cellularLaunchState = .failed(message)
        feedbackGenerator.prepare()
        feedbackGenerator.notificationOccurred(.error)
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    func presentError(title: String, error: Error) {
        let lower = title.lowercased()
        let guidance: String
        if lower.contains("pairing") {
            guidance = "Check that your pairing record belongs to this iPhone. Import a valid record in Device Setup and try again."
        } else if lower.contains("image") {
            guidance = "Connect LocalDevVPN, open Device Setup and prepare the developer image again."
        } else if lower.contains("keepalive") {
            guidance = "Background updates may be unreliable. Check the connection and keep Pinpoint open while testing."
        } else if lower.contains("tunnel") || lower.contains("simulation") || lower.contains("connection") {
            guidance = "Check LocalDevVPN and Device Setup. If using mobile data, follow the guided cellular setup before retrying."
        } else {
            guidance = "Try the operation again. If it still fails, check Connection diagnostics in Settings."
        }
        presentError(title: title, message: guidance + "\n\nTechnical details: " + error.localizedDescription)
    }

    func presentError(title: String, message: String) {
        PinpointLog.shared.add(title, severity: "Error")
        alert = AppAlert(title: title, message: message)
    }

    func publishSimulationEvent(
        _ kind: SimulationEventKind,
        coordinate: SelectedCoordinate? = nil
    ) {
        let event = SimulationEvent(kind: kind, coordinate: coordinate)
        simulationEvent = event
        PinpointLog.shared.add(event.accessibilityAnnouncement, severity: kind == .connectionLost ? "Error" : "Info")
        if kind == .started || kind == .moved || kind == .cellularReady {
            lastLocationWrite = .now
            recoveryCoordinate = nil
        }
        refreshSimulationActivity()

        if UserDefaults.standard.object(forKey: "pinpointHaptics") as? Bool ?? true {
            feedbackGenerator.prepare()
            feedbackGenerator.notificationOccurred(kind == .connectionLost ? .error : .success)
        }
        UIAccessibility.post(notification: .announcement, argument: event.accessibilityAnnouncement)
    }

    func invalidateConnectionReadiness() {
        tunnelState = .required
        developerImageState = .required
        preparationMessage = "Reconnect LocalDevVPN and prepare the device again"
    }
}

enum GuidedLaunchRoute {
    case wifi
    case cellular
}
