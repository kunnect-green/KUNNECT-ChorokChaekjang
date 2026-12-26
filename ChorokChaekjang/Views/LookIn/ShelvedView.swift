import SwiftUI
import SwiftData

/// 한 칸이 책장에 꽂히는 순간. 보상은 연속 기록이 아니라, 채워지는 책 한 권이에요.
/// 듀오링고의 레슨 끝 화면(캐릭터 축하 + 통계 카드)을 옮겼어요.
///   책등이 선반에 내려앉으면 → 옆의 식물이 기뻐하고 잎·꽃잎이 흩날려요 → 쌓인 것 카드 세 장이 차례로 나와요.
/// 경험치·정확도·연속 일수 대신 '이번 권의 칸', '고른 마음', '편지까지 남은 날'만 보여 줘요.
/// 닫기 버튼은 처음부터 누를 수 있어요(애니메이션이 흐름을 막지 않아요).
struct ShelvedView: View {
    let plant: Plant
    let shelved: Librarian.Shelved

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var bookEntries: [Entry]
    @Query private var allEntries: [Entry]
    @Query private var letters: [Letter]
    @State private var placed = false
    @State private var showCards = false
    @State private var cheer: PlantCue?
    /// 카드 숫자가 0에서 차오르도록
    @State private var slotValue = 0
    @State private var thirdValue = 0

    init(plant: Plant, shelved: Librarian.Shelved) {
        self.plant = plant
        self.shelved = shelved
        let number = shelved.book.number
        _bookEntries = Query(filter: #Predicate<Entry> { $0.bookNumber == number }, sort: \Entry.slot)
    }

    private var earlier: [Entry] { bookEntries.filter { $0.slot < shelved.entry.slot } }

    /// 아직 오지 않은 맡겨 둔 편지
    private var sealedLetter: Letter? {
        letters.filter { $0.closedAt == nil && !$0.isFarewell && !$0.hasArrived(now: AppClock.now) }
            .min { $0.arrivesAt < $1.arrivesAt }
    }

    var body: some View {
        VStack(spacing: 20) {
            // 선반 — 왼쪽에 식물, 오른쪽에 책등
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 2) {
                    InteractivePlantView(stage: 2, water: .fine, cue: cheer)
                        .frame(width: 112, height: 112)
                        // 그림 틀 아래 여백만큼 내려 화분이 선반에 닿게 해요.
                        .offset(y: 9)
                        .padding(.trailing, 14)
                    Spines(emotions: earlier.map(\.emotion), spineWidth: 30, height: 150)
                    Spines(emotions: [shelved.entry.emotion], spineWidth: 30, height: 150)
                        .offset(y: placed ? 0 : -190)
                        .rotationEffect(.degrees(placed ? 0 : 9), anchor: .bottom)
                        .opacity(placed ? 1 : 0)
                    Spacer(minLength: 0)
                }
                .frame(height: 170, alignment: .bottom)
                ShelfPlank()
            }
            .padding(.top, 8)
            .padding(.horizontal, 12)

            VStack(spacing: 10) {
                Text(shelved.completed ? Copy.bookDone : Copy.slotFilled(shelved.entry.slot))
                    .font(Typo.display)
                    .tracking(Tracking.display)
                    .foregroundStyle(Palette.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if shelved.completed {
                    Text("『\(shelved.book.title(plantName: plant.name))』")
                        .font(Typo.title)
                        .foregroundStyle(Palette.brand)
                        .multilineTextAlignment(.center)
                    Text("책장에서 언제든 펼쳐 볼 수 있어요.")
                        .font(Typo.body)
                        .foregroundStyle(Palette.textSecondary)
                }
            }

            statCards
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            LeafConfetti(trigger: placed)
                .frame(height: 460)
        }
        .sensoryFeedback(.success, trigger: placed)
        .task { await play() }
    }

    // MARK: 쌓인 것 카드

    private var statCards: some View {
        let letterDays = sealedLetter.map { Cycle.daysUntil($0.arrivesAt, from: AppClock.now) }
        return HStack(spacing: 10) {
            StatCard(label: "이번 권", symbol: "books.vertical.fill", tint: Palette.brand, wash: Palette.secondary) {
                Text("\(slotValue) / \(Cycle.slotsPerBook)")
                    .contentTransition(.numericText(value: Double(slotValue)))
            }
            .cardEntrance(showCards, index: 0, reduceMotion: reduceMotion)

            StatCard(label: "고른 마음", symbol: "leaf.fill", tint: shelved.entry.emotion.group.ink,
                     wash: shelved.entry.emotion.group.wash) {
                Text(shelved.entry.emotion.label)
            }
            .cardEntrance(showCards, index: 1, reduceMotion: reduceMotion)

            if let letterDays {
                StatCard(label: "편지까지", symbol: "envelope.fill", tint: Palette.accent, wash: Palette.paper) {
                    Text(letterDays == 0 ? "오늘" : "\(thirdValue)일")
                        .contentTransition(.numericText(value: Double(thirdValue)))
                }
                .cardEntrance(showCards, index: 2, reduceMotion: reduceMotion)
            } else {
                StatCard(label: "쌓인 칸", symbol: "square.stack.fill", tint: Palette.accent, wash: Palette.paper) {
                    Text("\(thirdValue)칸")
                        .contentTransition(.numericText(value: Double(thirdValue)))
                }
                .cardEntrance(showCards, index: 2, reduceMotion: reduceMotion)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 차례

    private func play() async {
        let thirdTarget = sealedLetter.map { Cycle.daysUntil($0.arrivesAt, from: AppClock.now) } ?? allEntries.count
        if reduceMotion {
            withAnimation(Motion.reduced) {
                placed = true
                showCards = true
                slotValue = shelved.entry.slot
                thirdValue = thirdTarget
            }
            cheer = PlantCue(kind: .cheer)
            return
        }
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.spring(response: 0.55, dampingFraction: 0.78)) { placed = true }
        try? await Task.sleep(for: .milliseconds(280))
        cheer = PlantCue(kind: .cheer)
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(Motion.standard) { showCards = true }
        try? await Task.sleep(for: .milliseconds(250))
        withAnimation(.smooth(duration: 0.6)) {
            slotValue = shelved.entry.slot
            thirdValue = thirdTarget
        }
    }
}

/// 쌓인 것 카드 한 장 — 위에 이름 띠, 아래에 값
private struct StatCard<Value: View>: View {
    let label: String
    let symbol: String
    let tint: Color
    let wash: Color
    @ViewBuilder var value: Value

    var body: some View {
        VStack(spacing: 0) {
            Text(label)
                .font(Typo.label)
                .foregroundStyle(Palette.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(wash)
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.footnote)
                    .foregroundStyle(tint)
                value
                    .font(Typo.headline.monospacedDigit())
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(Palette.surface)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint, lineWidth: 2))
    }
}

private extension View {
    /// 카드가 하나씩 차례로 떠올라요.
    func cardEntrance(_ shown: Bool, index: Int, reduceMotion: Bool) -> some View {
        self
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .scaleEffect(shown || reduceMotion ? 1 : 0.92)
            .animation(reduceMotion ? Motion.reduced : .spring(response: 0.5, dampingFraction: 0.8).delay(Double(index) * 0.12),
                       value: shown)
    }
}

/// 나무 선반 한 줄
struct ShelfPlank: View {
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Palette.sand).frame(height: 9)
            Rectangle().fill(Palette.sandShade).frame(height: 4)
        }
        .accessibilityHidden(true)
    }
}
