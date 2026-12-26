import Foundation
import Observation
import LocalAuthentication

/// Face ID / 기기 암호로 책장을 잠가요 (설정에서 켜기)
@MainActor @Observable
final class AppLock {
    static let enabledKey = "appLockEnabled"
    var isLocked: Bool

    init() {
        isLocked = UserDefaults.standard.bool(forKey: AppLock.enabledKey)
    }

    var isEnabled: Bool { UserDefaults.standard.bool(forKey: AppLock.enabledKey) }

    func lockIfNeeded() {
        if isEnabled { isLocked = true }
    }

    func unlock() async {
        guard isEnabled else { isLocked = false; return }
        let context = LAContext()
        context.localizedCancelTitle = "취소"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // 기기에 암호가 없으면 잠금을 쓸 수 없어요.
            isLocked = false
            return
        }
        do {
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                      localizedReason: "초록책장의 기록을 열어요")
            if ok { isLocked = false }
        } catch {
            // 취소하면 잠긴 채로 둬요.
        }
    }

    /// 설정에서 켤 때 한 번 확인해요.
    static func canUseLock() -> Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }
}
