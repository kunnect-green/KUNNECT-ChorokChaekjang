import Foundation
import SwiftData
import WidgetKit
import UserNotifications

/// 기록·편지·설정이 바뀌면 알림 예약과 위젯을 한꺼번에 새로 고쳐요.
@MainActor
enum AppSync {
    static func refresh(context: ModelContext) async {
        guard let plant = try? context.fetch(FetchDescriptor<Plant>()).first else {
            await Notifier.cancelAll()
            SnapshotStore.clear()
            WidgetCenter.shared.reloadAllTimelines()
            return
        }
        let entries = (try? context.fetch(FetchDescriptor<Entry>())) ?? []
        let letters = (try? context.fetch(FetchDescriptor<Letter>())) ?? []
        let books = (try? context.fetch(FetchDescriptor<Book>())) ?? []
        let today = Today(plant: plant, entries: entries, letters: letters, books: books, now: AppClock.now)

        await Notifier.reschedule(plant: plant, today: today)

        // 위젯에는 가장 최근 식물 사진을 작게 줄여서 넘겨요.
        let latestPhoto = entries.filter { $0.photoData != nil }.max { $0.date < $1.date }
        var thumbnail: Data?
        if let data = latestPhoto?.photoData {
            thumbnail = await Task.detached(priority: .utility) { PhotoTool.thumbnailData(data) }.value
        }
        let waiting = today.arrivedLetter ?? today.sealedLetter
        SnapshotStore.save(WidgetSnapshot(
            plantName: plant.name,
            letterArrivesAt: waiting?.arrivesAt,
            hasPhoto: thumbnail != nil,
            photoDate: latestPhoto?.date,
            clockOffset: AppClock.offset,
            updatedAt: .now
        ), photo: thumbnail)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// 모든 기록 지우기
    static func eraseEverything(context: ModelContext) async {
        try? context.delete(model: Entry.self)
        try? context.delete(model: Letter.self)
        try? context.delete(model: Book.self)
        try? context.delete(model: Plant.self)
        try? context.save()
        Garden.reset()
        AppClock.offset = 0
        await Notifier.cancelAll()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        SnapshotStore.clear()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
