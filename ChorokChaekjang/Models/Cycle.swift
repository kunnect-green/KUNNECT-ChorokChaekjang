import Foundation

/// 앱의 '지금'. 시연 모드에서 날짜를 앞당길 수 있어서, 앱 안에서는 Date.now 대신 이걸 써요.
enum AppClock {
    static let offsetKey = "demo.clockOffset"

    /// 앞당긴 시간(초)
    static var offset: TimeInterval {
        get { UserDefaults.standard.double(forKey: offsetKey) }
        set { UserDefaults.standard.set(newValue, forKey: offsetKey) }
    }

    static var now: Date { Date.now.addingTimeInterval(offset) }

    /// 앱의 날짜를 실제 시각으로 (알림 예약에 써요)
    static func real(_ appDate: Date) -> Date { appDate.addingTimeInterval(-offset) }
}

/// 편지 한 통 = 4주 = 들여다보기 4번 = 책 한 권
/// 베타테스트에서는 한 칸 = 3.5일, 편지 = 14일로 줄여서 써요.
enum Pace: String, CaseIterable, Identifiable {
    case standard, beta
    var id: String { rawValue }

    static let key = "cycle.pace"
    static var current: Pace {
        Pace(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .standard
    }

    var letterDays: Int { self == .beta ? 14 : 28 }
    var label: String { self == .beta ? "2주 (베타테스트)" : "4주 (기본)" }
}

enum Cycle {
    static let slotsPerBook = 4

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "ko_KR")
        cal.timeZone = .autoupdatingCurrent
        return cal
    }()

    static var letterDays: Int { Pace.current.letterDays }
    /// 한 칸의 길이 (기본 7일)
    static var slotSeconds: TimeInterval { Double(letterDays) * 86_400 / Double(slotsPerBook) }
    /// "4주", "2주"
    static var letterSpan: String { "\(letterDays / 7)주" }

    /// 편지 도착일 — 쓴 날로부터 28일 뒤의 0시. 그날이 되면 온 것으로 쳐요.
    static func arrival(writtenAt: Date) -> Date {
        let day = calendar.date(byAdding: .day, value: letterDays, to: writtenAt) ?? writtenAt
        return calendar.startOfDay(for: day)
    }

    /// 달력 날짜로 센 남은 날 (지났으면 0)
    static func daysUntil(_ date: Date, from now: Date) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        return max(days, 0)
    }

    /// 지금 칸이 시작된 때. 칸은 권을 시작한 날부터 7일씩 끊어요.
    static func windowStart(anchor: Date, now: Date) -> Date {
        let base = calendar.startOfDay(for: anchor)
        let elapsed = max(now.timeIntervalSince(base), 0)
        return base.addingTimeInterval(floor(elapsed / slotSeconds) * slotSeconds)
    }
}

/// 홈 화면이 지금 무엇을 보여 줄지 정하는 요약
struct Today {
    /// 맡겨 두고 아직 오지 않은 편지
    var sealedLetter: Letter?
    /// 도착했고 아직 답장(또는 닫기) 전인 편지
    var arrivedLetter: Letter?
    /// 채우는 중인 권
    var openBook: Book?
    var openBookEntries: [Entry] = []
    /// 이번 칸에 이미 남긴 들여다보기
    var entryThisWindow: Entry?
    var latestEntry: Entry?
    /// 다음 칸이 열리는 때
    var nextWindowStart: Date = .distantFuture
    /// 두 칸 넘게 쉬다 돌아왔는지
    var isReturning = false

    @MainActor
    init(plant: Plant, entries: [Entry], letters: [Letter], books: [Book], now: Date) {
        let sortedEntries = entries.sorted { $0.date < $1.date }
        latestEntry = sortedEntries.last

        let waiting = letters.filter { $0.closedAt == nil && !$0.isFarewell }.sorted { $0.arrivesAt < $1.arrivesAt }
        arrivedLetter = waiting.first { $0.hasArrived(now: now) }
        sealedLetter = waiting.first { !$0.hasArrived(now: now) }

        let latestBook = books.max { $0.number < $1.number }
        if let latestBook, latestBook.isOpen {
            openBook = latestBook
            openBookEntries = sortedEntries.filter { $0.bookNumber == latestBook.number }
        }

        let anchor = latestBook?.startedAt ?? plant.createdAt
        let start = Cycle.windowStart(anchor: anchor, now: now)
        entryThisWindow = sortedEntries.last { $0.date >= start }
        nextWindowStart = start.addingTimeInterval(Cycle.slotSeconds)
        if let last = latestEntry {
            isReturning = now.timeIntervalSince(last.date) > Cycle.slotSeconds * 2
        }
    }
}
