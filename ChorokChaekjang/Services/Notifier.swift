import Foundation
import UserNotifications
import os

/// 알림은 두 가지뿐이에요. 모두 기기 안에서 예약해요 (서버·푸시 서비스 없음).
/// 1. 주 1회까지 — "요즘 몰랑이는 어떤가요?" (요일·시간은 설정에서 바꿔요. 지난 7일 안에 들여다봤으면 보내지 않아요)
/// 2. 편지 도착 — 쓴 날로부터 28일 뒤
///
/// 답이 없어도 다시 보내지 않고, 문구도 재촉하지 않아요. 6주 넘게 앱을 열지 않으면 주간 알림은 저절로 멈춰요.
/// 앱이 열릴 때마다, 그리고 기록·설정이 바뀔 때마다 전부 지우고 다시 예약해요.
enum Notifier {
    static let idPrefix = "chorok."
    /// 편지 도착 알림을 보내는 시각
    static let letterHour = 10
    static let weeksAhead = 6

    enum Action {
        static let lookIn = "lookin"
        static let letter = "letter"
    }

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func cancelAll() async {
        let center = UNUserNotificationCenter.current()
        let ours = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)
    }

    @MainActor
    static func reschedule(plant: Plant, today: Today) async {
        await cancelAll()
        guard plant.notifyOn else { return }
        let status = await authorizationStatus()
        #if DEBUG
        Logger(subsystem: "chorok", category: "notify").notice("알림 권한 상태: \(status.rawValue, privacy: .public)")
        #endif
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        let center = UNUserNotificationCenter.current()
        let cal = Cycle.calendar
        let realNow = Date.now

        // 편지 도착
        var arrivalDay: Date?
        if let letter = today.sealedLetter {
            arrivalDay = letter.arrivesAt
            let fire = AppClock.real(letter.arrivesAt).addingTimeInterval(Double(letterHour) * 3600)
            if fire > realNow {
                let text = Copy.letterNotification(plant.name)
                try? await center.add(request(id: "letter", title: text.title, body: text.body,
                                              action: Action.letter, at: fire))
            }
        }

        // 주 1회
        guard plant.isTogether else { return }
        var comps = DateComponents()
        comps.weekday = min(max(plant.notifyWeekday, 1), 7)
        comps.hour = plant.notifyHour
        comps.minute = plant.notifyMinute
        let text = Copy.weeklyNotification(plant.name)
        var cursor = realNow
        for index in 0..<weeksAhead {
            guard let fire = cal.nextDate(after: cursor, matching: comps, matchingPolicy: .nextTime) else { break }
            cursor = fire
            let appDate = fire.addingTimeInterval(AppClock.offset)
            // 지난 7일 안에 들여다봤으면 그 안부는 보내지 않아요. (주 단위 칸이 없어져서 마지막 기록을 기준으로 해요)
            if let last = today.latestEntry, appDate.timeIntervalSince(last.date) < 7 * 86_400 { continue }
            // 편지가 오는 날에는 편지 알림만 보내요.
            if let arrivalDay, cal.isDate(appDate, inSameDayAs: arrivalDay) { continue }
            try? await center.add(request(id: "weekly.\(index)", title: text.title, body: text.body,
                                          action: Action.lookIn, at: fire))
        }
        #if DEBUG
        let pending = await center.pendingNotificationRequests().map(\.identifier).sorted()
        Logger(subsystem: "chorok", category: "notify").notice("예약된 알림: \(pending.joined(separator: ", "), privacy: .public)")
        #endif
    }

    /// 시연 모드에서 날짜를 건너뛰어 편지가 도착했을 때, 몇 초 뒤 도착 알림을 보여 줘요.
    static func fireLetterSoon(plantName: String) async {
        let text = Copy.letterNotification(plantName)
        let content = content(title: text.title, body: text.body, action: Action.letter)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 4, repeats: false)
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: idPrefix + "demo.letter", content: content, trigger: trigger))
    }

    private static func content(title: String, body: String, action: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["action": action]
        content.threadIdentifier = "chorok"
        return content
    }

    private static func request(id: String, title: String, body: String, action: String, at date: Date) -> UNNotificationRequest {
        let comps = Cycle.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        return UNNotificationRequest(identifier: idPrefix + id,
                                     content: content(title: title, body: body, action: action), trigger: trigger)
    }
}
