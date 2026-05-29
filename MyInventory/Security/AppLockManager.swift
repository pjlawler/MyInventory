import Foundation
import Observation
import LocalAuthentication

@MainActor
@Observable
final class AppLockManager {
    static let shared = AppLockManager()

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: enabledKey) }
    }

    /// True when the app's content should be hidden behind the lock screen.
    var isLocked: Bool

    var lastError: String?

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private let enabledKey = "security.appLock.enabled"
    @ObservationIgnored private var isAuthenticating = false

    private init() {
        let enabled = defaults.bool(forKey: enabledKey)
        self.isEnabled = enabled
        // Start locked when the feature is on, so a cold launch requires auth.
        self.isLocked = enabled
    }

    /// Whether the device can verify the owner via biometrics or passcode.
    var canAuthenticate: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    var biometryLabel: String {
        switch currentBiometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    var biometryIconName: String {
        switch currentBiometryType {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        default: return "lock.fill"
        }
    }

    private var currentBiometryType: LABiometryType {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
        return context.biometryType
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if !enabled { isLocked = false }
    }

    func lockIfEnabled() {
        if isEnabled { isLocked = true }
    }

    func authenticate() async {
        guard isLocked, !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedFallbackTitle = "Use Passcode"

        var policyError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &policyError) else {
            // No biometrics or passcode is set up — don't trap the user out of their data.
            lastError = policyError?.localizedDescription
            isLocked = false
            return
        }

        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Unlock MyInventory to view your inventory."
            )
            if success {
                lastError = nil
                isLocked = false
            }
        } catch {
            lastError = error.localizedDescription
            // Stay locked; the user can retry from the lock screen.
        }
    }
}
