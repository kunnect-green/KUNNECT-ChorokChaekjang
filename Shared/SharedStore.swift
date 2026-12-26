import Foundation

/// 앱과 홈 위젯이 함께 쓰는 정보
/// 위젯은 앱의 데이터베이스를 직접 읽지 않고, 앱이 남겨 둔 작은 요약(스냅숏)과 사진 한 장만 읽어요.
enum SharedConfig {
    /// Xcode의 Signing & Capabilities > App Groups 값과 같아야 해요.
    static let appGroupID = "group.kr.kunnect.chorokchaekjang"
    static let snapshotKey = "widget.snapshot.v2"
    static let widgetKind = "ChorokPlantWidget"
    static let photoFileName = "widget-photo.jpg"
}

/// 위젯에 보여 줄 요약
struct WidgetSnapshot: Codable, Equatable {
    var plantName: String
    /// 맡겨 둔 편지가 도착하는 날 (없으면 nil)
    var letterArrivesAt: Date?
    /// 가장 최근에 찍은 식물 사진이 있는지 (사진 자체는 공유 폴더의 파일로 둬요)
    var hasPhoto: Bool
    /// 사진을 찍은 날
    var photoDate: Date?
    /// 시연 모드에서 앞당긴 시간(초). 위젯도 같은 '오늘'을 써요.
    var clockOffset: TimeInterval
    var updatedAt: Date

    static let placeholder = WidgetSnapshot(
        plantName: "몰랑이",
        letterArrivesAt: Calendar.current.date(byAdding: .day, value: 12, to: .now),
        hasPhoto: false,
        photoDate: nil,
        clockOffset: 0,
        updatedAt: .now
    )

    /// date 기준으로 편지 도착까지 남은 날 (도착했으면 0, 맡긴 편지가 없으면 nil)
    func daysUntilLetter(from date: Date) -> Int? {
        guard let letterArrivesAt else { return nil }
        let cal = Calendar.current
        let today = cal.startOfDay(for: date.addingTimeInterval(clockOffset))
        let days = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: letterArrivesAt)).day ?? 0
        return max(days, 0)
    }
}

enum SnapshotStore {
    /// App Group을 쓸 수 없는 환경(무료 계정 등)에서는 nil이 될 수 있어요.
    private static var defaults: UserDefaults? { UserDefaults(suiteName: SharedConfig.appGroupID) }

    private static var photoURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: SharedConfig.appGroupID)?
            .appendingPathComponent(SharedConfig.photoFileName)
    }

    static func save(_ snapshot: WidgetSnapshot, photo: Data?) {
        if let url = photoURL {
            if let photo {
                try? photo.write(to: url, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: url)
            }
        }
        guard let defaults, let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: SharedConfig.snapshotKey)
    }

    static func load() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: SharedConfig.snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static func loadPhoto() -> Data? {
        guard let url = photoURL else { return nil }
        return try? Data(contentsOf: url)
    }

    static func clear() {
        defaults?.removeObject(forKey: SharedConfig.snapshotKey)
        if let url = photoURL { try? FileManager.default.removeItem(at: url) }
    }
}

/// 식물 그림(마스코트)의 잎 모양을 정하는 값이에요.
/// 초록책장에는 키우는 가상 식물이 없어요. 그림은 편지를 맡아 두고 전해 주는 길잡이로만 나와요.
enum WaterState: Int, Codable {
    case fresh, fine, soon, thirsty
}
