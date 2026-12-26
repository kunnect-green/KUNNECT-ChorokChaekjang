import WidgetKit
import SwiftUI

/// 홈 화면 위젯 (소형) — 지난주 식물 사진과 "편지 도착까지 12일"
/// 알림 대신 '늘 보이는 계기'예요. 앱을 열지 않아도 자정마다 남은 날이 줄어들도록 타임라인을 미리 만들어 둬요.
struct PlantEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let photo: Data?
    let isPlaceholder: Bool

    var daysLeft: Int? { snapshot.daysUntilLetter(from: date) }

    var line: String {
        guard let daysLeft else { return "이번 주는 어떤가요?" }
        return daysLeft == 0 ? "편지가 도착했어요" : "편지 도착까지 \(daysLeft)일"
    }
}

struct PlantProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlantEntry {
        PlantEntry(date: .now, snapshot: .placeholder, photo: nil, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (PlantEntry) -> Void) {
        let snap = SnapshotStore.load()
        // 위젯 고르는 화면(미리 보기)에서는 예시를 그대로 보여 줘요.
        completion(PlantEntry(date: .now, snapshot: snap ?? .placeholder, photo: SnapshotStore.loadPhoto(),
                              isPlaceholder: snap == nil && !context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PlantEntry>) -> Void) {
        let snap = SnapshotStore.load()
        let base = snap ?? .placeholder
        let photo = SnapshotStore.loadPhoto()
        let cal = Calendar.current
        var entries = [PlantEntry(date: .now, snapshot: base, photo: photo, isPlaceholder: snap == nil)]
        let today = cal.startOfDay(for: .now)
        for day in 1...7 {
            if let date = cal.date(byAdding: .day, value: day, to: today) {
                entries.append(PlantEntry(date: date, snapshot: base, photo: photo, isPlaceholder: snap == nil))
            }
        }
        completion(Timeline(entries: entries, policy: .after(entries.last?.date ?? .now)))
    }
}

struct ChorokWidgetView: View {
    let entry: PlantEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Spacer(minLength: 0)
            if entry.photo == nil {
                PlantArtView(stage: 2, water: .fine)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Text(entry.snapshot.plantName)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(entry.line)
                .font(.footnote.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(entry.photo == nil ? Palette.text : Color.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.snapshot.plantName), \(entry.line)")
    }
}

/// 위젯 바탕 — 사진이 있으면 사진을 가득 채우고, 글씨가 읽히도록 아래쪽만 어둡게 해요.
struct ChorokWidgetBackground: View {
    let photo: Data?

    var body: some View {
        if let photo, let image = UIImage(data: photo) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .overlay {
                    LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .center, endPoint: .bottom)
                }
        } else {
            Palette.background
        }
    }
}

struct ChorokPlantWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SharedConfig.widgetKind, provider: PlantProvider()) { entry in
            ChorokWidgetView(entry: entry)
                // 앱 데이터가 아직 없으면 예시 값을 진짜처럼 보이지 않게 가려요.
                .redacted(reason: entry.isPlaceholder ? .placeholder : [])
                .containerBackground(for: .widget) { ChorokWidgetBackground(photo: entry.photo) }
        }
        .configurationDisplayName("나의 식물")
        .description("지난주 식물 사진과 편지 도착까지 남은 날을 보여 줘요.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct ChorokWidgetBundle: WidgetBundle {
    var body: some Widget {
        ChorokPlantWidget()
    }
}

#Preview(as: .systemSmall) {
    ChorokPlantWidget()
} timeline: {
    PlantEntry(date: .now, snapshot: .placeholder, photo: nil, isPlaceholder: false)
}
