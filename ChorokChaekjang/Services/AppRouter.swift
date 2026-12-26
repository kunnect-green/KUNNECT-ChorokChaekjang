import Foundation
import Observation
import UserNotifications

/// 알림을 눌렀을 때 들여다보기나 편지를 바로 열어 주는 연결 고리
@MainActor @Observable
final class AppRouter {
    static let shared = AppRouter()
    var openLookIn = false
    var openLetter = false
}

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        let action = response.notification.request.content.userInfo["action"] as? String
        await MainActor.run {
            switch action {
            case Notifier.Action.lookIn: AppRouter.shared.openLookIn = true
            case Notifier.Action.letter: AppRouter.shared.openLetter = true
            default: break
            }
        }
    }
}
