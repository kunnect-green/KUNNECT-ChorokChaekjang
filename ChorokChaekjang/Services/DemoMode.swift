import SwiftUI
import SwiftData

/// 시연 모드 — 발표에서 4주를 기다릴 수 없어서, 앱의 기준 날짜를 앞당겨요.
/// 3주치 예시를 불러온 뒤 4번째 들여다보기 → 책 완성 → 편지 도착까지 2분 안에 보여 줄 수 있어요.
@MainActor
enum DemoMode {
    static let enabledKey = "demo.enabled"

    static var isOn: Bool { UserDefaults.standard.bool(forKey: enabledKey) }

    /// 날짜를 앞당겨요. 그사이 편지 도착일을 지나면 도착 알림을 몇 초 뒤에 보여 줘요.
    static func skip(days: Int, context: ModelContext) async {
        let before = AppClock.now
        AppClock.offset += Double(days) * 86_400
        let after = AppClock.now
        if let plant = try? context.fetch(FetchDescriptor<Plant>()).first {
            let letters = (try? context.fetch(FetchDescriptor<Letter>())) ?? []
            let crossed = letters.contains { $0.closedAt == nil && $0.arrivesAt > before && $0.arrivesAt <= after }
            if crossed, plant.notifyOn { await Notifier.fireLetterSoon(plantName: plant.name) }
        }
        await AppSync.refresh(context: context)
    }

    static func resetClock(context: ModelContext) async {
        AppClock.offset = 0
        await AppSync.refresh(context: context)
    }

    #if DEBUG
    /// 개발용: 앱을 `-seedDemo` 인자로 켜면 3주치 예시로 바로 시작해요. (Debug 빌드에만 있어요)
    /// `-seedDemoBook`으로 켜면 4번째 칸까지 채워 1권이 완성된 상태로 시작해요. (책 넘겨 보기 확인용)
    static func seedIfRequested(context: ModelContext) async {
        let arguments = ProcessInfo.processInfo.arguments
        let farewell = arguments.contains("-seedDemoFarewell")
        let fullBook = farewell || arguments.contains("-seedDemoBook")
        guard fullBook || arguments.contains("-seedDemo") else { return }
        UserDefaults.standard.set(true, forKey: enabledKey)
        AppClock.offset = 0
        let plant: Plant
        if let existing = try? context.fetch(FetchDescriptor<Plant>()).first {
            plant = existing
        } else {
            plant = Plant(name: "몰랑이", orgCode: "", createdAt: AppClock.now)
            context.insert(plant)
        }
        await loadSample(plant: plant, context: context)
        if fullBook { await completeSampleBook(plant: plant, context: context) }
        if farewell { await sayFarewell(plant: plant, context: context) }
    }

    /// 식물이 떠나 마지막 권을 닫고 마지막 편지를 받은 상태 (`-seedDemoFarewell`)
    private static func sayFarewell(plant: Plant, context: ModelContext) async {
        let now = AppClock.now
        let entries = (try? context.fetch(FetchDescriptor<Entry>())) ?? []
        Librarian.closeLastBook(plant: plant, context: context, now: now)
        let letter = Letter(number: 0, starter: "", body: FarewellView.text(plantName: plant.name, entries: entries),
                            writtenAt: now, arrivesAt: now, bookNumber: 1)
        letter.isFarewell = true
        letter.openedAt = now
        letter.closedAt = now
        context.insert(letter)
        try? context.save()
        await AppSync.refresh(context: context)
    }

    /// 예시 1권에 4번째 칸을 꽂아 권을 닫아요.
    private static func completeSampleBook(plant: Plant, context: ModelContext) async {
        let question = QuestionCard.forWeek(index: 3, organization: plant.organization)
        let line = "새 잎이 하나 더 났다. 나도 요즘은 조금 가벼웠다."
        Librarian.shelve(context: context, photo: DemoPhoto.make(index: 3), emotion: .proud, plantMoodID: "sprout",
                         care: [.look], line: line, question: question, questionText: question.resolved(plantName: plant.name),
                         kind: .weekly, now: AppClock.now)
        await AppSync.refresh(context: context)
    }
    #endif

    /// 지금 기록을 지우고 3주치 예시(식물 '몰랑이', 편지 한 통, 세 칸)를 넣어요.
    /// 화면이 붙들고 있는 식물은 지우지 않고 내용만 바꿔요.
    static func loadSample(plant: Plant, context: ModelContext) async {
        try? context.delete(model: Entry.self)
        try? context.delete(model: Letter.self)
        try? context.delete(model: Book.self)
        Garden.reset()
        let cal = Cycle.calendar
        let now = AppClock.now
        func ago(_ slots: Int) -> Date { now.addingTimeInterval(-Double(slots) * Cycle.slotSeconds) }

        plant.name = "몰랑이"
        plant.orgCode = ""
        plant.createdAt = ago(3)
        plant.status = .together
        plant.leftAt = nil
        let book = Book(number: 1, startedAt: ago(3))
        context.insert(book)

        let samples: [(Int, Entry.Kind, Emotion, String, String, String)] = [
            (3, .first, .flutter, "", "", ""),
            (2, .weekly, .tired, "thirsty", "water,soil", "야근이 이어진 주. 몰랑이도 나도 물이 필요했다."),
            (1, .weekly, .calm, "comfy", "leaves", "")
        ]
        for (index, sample) in samples.enumerated() {
            let question = QuestionCard.forWeek(index: index, organization: plant.organization)
            let entry = Entry(date: ago(sample.0), photoData: DemoPhoto.make(index: index),
                              emotion: sample.2, plantMoodID: sample.3, line: sample.5,
                              questionID: sample.5.isEmpty ? "" : question.id,
                              questionText: sample.5.isEmpty ? "" : question.resolved(plantName: plant.name),
                              bookNumber: 1, slot: index + 1, kind: sample.1)
            entry.careRaw = sample.4
            context.insert(entry)
        }

        let written = ago(3)
        let arrives = cal.startOfDay(for: written.addingTimeInterval(Cycle.slotSeconds * 4))
        context.insert(Letter(number: 1, starter: Copy.starters(first: true)[1],
                              body: "잠깐 멈춰도 괜찮다는 거야. 오늘 흙을 만지면서 느꼈던 그 조용함을 기억해 줘.",
                              writtenAt: written, arrivesAt: arrives, bookNumber: 1))
        try? context.save()
        await AppSync.refresh(context: context)
    }
}

/// 시연용 식물 사진. 카메라가 없는 시뮬레이터나 예시 데이터에서만 써요. (실제 기록은 모두 실물 사진이에요)
@MainActor
enum DemoPhoto {
    static func make(index: Int) -> Data? {
        let renderer = ImageRenderer(content: DemoPhotoScene(index: index).frame(width: 600, height: 750))
        renderer.scale = 2
        return renderer.uiImage?.jpegData(compressionQuality: 0.8)
    }
}

/// 창가에 놓인 화분 그림
private struct DemoPhotoScene: View {
    let index: Int

    private var wall: Color {
        [Color(hex: 0xE9E2D0), Color(hex: 0xDCD9CC), Color(hex: 0xEADFC8), Color(hex: 0xD9DDD2)][index % 4]
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            wall
            // 창으로 들어온 빛
            Rectangle()
                .fill(Color.white.opacity(0.28))
                .frame(width: 260, height: 900)
                .rotationEffect(.degrees(24))
                .offset(x: CGFloat(index % 3) * 70 - 90, y: -120)
            // 창턱
            VStack(spacing: 0) {
                Rectangle().fill(Color(hex: 0xC2A27A)).frame(height: 14)
                Rectangle().fill(Color(hex: 0xA98A60)).frame(height: 190)
            }
            PlantArtView(stage: min(index + 1, 3), water: index == 1 ? .thirsty : .fine)
                .frame(width: 380, height: 380)
                .offset(x: CGFloat(index % 2) * 24 - 12, y: -150)
        }
        .clipped()
    }
}
