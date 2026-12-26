import SwiftUI

// MARK: - 길의 모양 (계산만)

/// 홈의 '한 권의 길' — 듀오링고 홈의 구조를 초록책장 약속으로 옮겼어요.
///   듀오링고 유닛 배너  →  지금 채우는 권 (번호 · 제목)
///   레슨 칸 길          →  들여다볼 때마다 한 칸, 네 칸 (주 단위 제한 없음, specs/007)
///   유닛 끝 상자        →  맡겨 둔 편지
/// 진행은 '채운 칸'으로만 보여 줘요. 놓친 주·잠긴 칸은 없어요. 앞으로 올 칸은 날짜만 흐리게 보여요.
struct BookPath {
    struct Slot: Identifiable {
        enum State {
            /// 채운 칸
            case filled(Entry)
            /// 지금 꽂을 수 있는 칸
            case current
            /// 앞으로 올 칸 (그 칸이 열리는 날. 편지가 먼저 왔으면 nil)
            case upcoming(Date?)
        }
        let number: Int
        let state: State
        var id: Int { number }
    }

    enum LetterState {
        case arrived(Letter)
        case sealed(Letter, days: Int)
        case none
    }

    var bookNumber: Int
    var title: String
    var filledCount: Int
    var slots: [Slot]
    var letter: LetterState
    /// 길가의 식물이 지금 하는 말
    var plantLine: String

    @MainActor
    init(plant: Plant, today: Today, books: [Book], entries: [Entry], now: Date) {
        let latest = books.max { $0.number < $1.number }
        let waitingBook = [today.arrivedLetter?.bookNumber, today.sealedLetter?.bookNumber]
            .compactMap { $0 }
            .contains(latest?.number ?? -1)

        // 보여 줄 권: 채우는 중인 권 → 편지를 기다리는 방금 완성한 권 → 다음 새 권
        let book: Book?
        let bookEntries: [Entry]
        if let open = today.openBook {
            book = open
            bookEntries = today.openBookEntries
        } else if let latest, waitingBook {
            book = latest
            bookEntries = entries.filter { $0.bookNumber == latest.number }.sorted { $0.slot < $1.slot }
        } else {
            book = nil
            bookEntries = []
        }
        bookNumber = book?.number ?? ((latest?.number ?? 0) + 1)
        title = book?.title(plantName: plant.name) ?? "\(Josa.attach(plant.name, "과", "와")) 채울 새 권"
        filledCount = bookEntries.count

        let canStart = plant.isTogether && today.arrivedLetter == nil
        var firstEmpty = true
        var list: [Slot] = []
        for n in 1...Cycle.slotsPerBook {
            if let entry = bookEntries.first(where: { $0.slot == n }) {
                list.append(Slot(number: n, state: .filled(entry)))
                continue
            }
            if firstEmpty, canStart {
                list.append(Slot(number: n, state: .current))
            } else {
                // 앞으로 올 칸은 날짜를 정해 두지 않아요. 찾고 싶을 때 오면 돼요.
                list.append(Slot(number: n, state: .upcoming(nil)))
            }
            firstEmpty = false
        }
        slots = list

        if let arrived = today.arrivedLetter {
            letter = .arrived(arrived)
        } else if let sealed = today.sealedLetter {
            letter = .sealed(sealed, days: Cycle.daysUntil(sealed.arrivesAt, from: now))
        } else {
            letter = .none
        }

        if !plant.isTogether {
            plantLine = PlantTalk.farewell
        } else if today.arrivedLetter != nil {
            plantLine = PlantTalk.letterArrived
        } else if filledCount >= Cycle.slotsPerBook {
            plantLine = PlantTalk.bookWaiting
        } else if today.entryThisWindow != nil {
            plantLine = PlantTalk.shelvedThisWeek
        } else if today.isReturning {
            plantLine = PlantTalk.returning
        } else {
            plantLine = PlantTalk.weekly
        }
    }
}

// MARK: - 권 배너

/// 듀오링고의 유닛 배너처럼, 지금 채우는 권을 두툼한 초록 카드로 보여 줘요.
struct BookBanner: View {
    let path: BookPath
    var onOpenBook: (() -> Void)?
    /// 책 화면이 이 버튼에서 커지며 열리도록 (iOS 18+)
    var zoomNamespace: Namespace.ID? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(path.bookNumber)권 · \(path.filledCount) / \(Cycle.slotsPerBook)칸")
                    .font(Typo.label)
                    .foregroundStyle(Palette.textSecondary)
                Text(path.title)
                    .font(Typo.title)
                    .tracking(Tracking.title)
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(Cycle.slotsPerBook)칸이 모이면 편지와 함께 한 권이 돼요")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            if let onOpenBook {
                Button(action: onOpenBook) {
                    Image(systemName: "book.closed.fill")
                        .font(.title3)
                        .foregroundStyle(Palette.text)
                        .frame(width: 48, height: 46)
                }
                .buttonStyle(ChunkyButtonStyle(face: Palette.surface, edge: Palette.secondaryEdge,
                                               stroke: Palette.secondaryEdge, depth: 3))
                .bookZoomSource(BookZoom.banner, in: zoomNamespace)
                .accessibilityLabel("이 권 펼쳐 보기")
            }
        }
        .padding(16)
        // 큰 버튼(들여다보기)만 진한 초록으로 두고, 권 배너는 옅은 잎색으로 한 걸음 물러나요. (specs/007)
        .chunky(RoundedRectangle(cornerRadius: 18, style: .continuous), face: Palette.secondary, edge: Palette.secondaryEdge)
    }
}

// MARK: - 길

/// 들판 속 산책로 — 네 칸이 흙길을 따라 쉼터처럼 놓이고, 끝에 맡겨 둔 편지가 있어요.
/// 걸어온 길(채운 칸 사이)의 점선은 진하게, 앞으로 갈 길은 옅게.
/// 들여다보기를 마치고 돌아오면 그 주의 칸이 위에서 떨어져 쾅 박히고(먼지·진동), 앞 칸에서 이어지는 점선이 채워져요.
struct BookPathView: View {
    let path: BookPath
    let plantName: String
    /// 위에 다른 화면(들여다보기·편지)이 덮여 있는지 — 박히는 장면은 덮개가 내려간 뒤에 보여 줘요.
    var covered: Bool = false
    var onStart: () -> Void
    var onOpenLetter: (Letter) -> Void
    var onWriteLetter: () -> Void
    var onOpenBook: () -> Void
    /// 칸이 박히기 직전에 그 칸이 화면에 보이도록 스크롤해 달라고 알려요. (칸 번호의 자리 id를 넘겨요)
    var onReveal: ((String) -> Void)? = nil
    /// 칸 말풍선의 '이 권 펼쳐 보기'에서 책 화면이 커지며 열리도록 (iOS 18+)
    var zoomNamespace: Namespace.ID? = nil
    /// 새 칸이 땅에 쾅 닿은 순간, 그 칸의 화면 좌표를 알려요. (씨앗이 여기서 튀어나와요)
    var onStampLanded: ((CGPoint) -> Void)? = nil

    /// 스크롤 기준점 id
    static func anchorID(_ slot: Int) -> String { "path.slot.\(slot)" }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.decor) private var decor
    /// 길의 화면 좌표 (스크롤할 때마다 다시 그리지 않도록 상자에만 담아 둬요)
    @State private var frameBox = FrameBox()
    /// 펼친 칸 카드 (칸 번호, 편지는 5)
    @State private var selected: Int?
    @State private var width: CGFloat = 354
    /// 새로 채워져 박히기를 기다리는 칸 (그때까지는 빈 자리로 보여요)
    @State private var hiddenSlot: Int?
    /// 마지막으로 박힌 칸과 그 신호
    @State private var stampSlot: Int?
    @State private var stampToken = 0
    @State private var thump = 0
    /// 새로 박힌 칸으로 이어지는 점선이 채워진 정도 (0...1)
    @State private var fillProgress: Double = 1

    private let topPad: CGFloat = 78
    private let spacing: CGFloat = 120
    private var letterIndex: Int { Cycle.slotsPerBook + 1 }
    private var height: CGFloat { topPad + spacing * CGFloat(Cycle.slotsPerBook) + 92 }

    private struct FillKey: Equatable {
        var book: Int
        var count: Int
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                straightPath
            } else {
                windingPath
            }
        }
        .onChange(of: FillKey(book: path.bookNumber, count: path.filledCount)) { old, new in
            selected = nil
            let nextInSameBook = new.book == old.book && new.count == old.count + 1
            let firstOfNextBook = new.book == old.book + 1 && new.count == 1
            guard nextInSameBook || firstOfNextBook else { return }
            hiddenSlot = new.count
            fillProgress = 0
            if !covered { playStamp() }
        }
        .onChange(of: covered) { _, isCovered in
            if !isCovered, hiddenSlot != nil { playStamp() }
        }
        .sensoryFeedback(.impact(weight: .heavy, intensity: 0.85), trigger: thump)
    }

    /// 덮개가 다 내려간 뒤, 칸이 떨어져 박히고 점선이 이어져요.
    private func playStamp() {
        guard let slot = hiddenSlot else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            guard hiddenSlot == slot else { return }
            // 칸이 화면 밖에 있으면 먼저 그 칸 쪽으로 내려가요.
            if let onReveal {
                onReveal(Self.anchorID(slot))
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 50 : 420))
            }
            if reduceMotion {
                withAnimation(Motion.reduced) {
                    hiddenSlot = nil
                    stampSlot = slot
                    fillProgress = 1
                }
                onStampLanded?(globalPoint(of: slot))
                return
            }
            stampSlot = slot
            hiddenSlot = nil
            stampToken += 1
            try? await Task.sleep(for: .milliseconds(200))
            thump += 1
            onStampLanded?(globalPoint(of: slot))
            withAnimation(.easeInOut(duration: 0.75)) { fillProgress = 1 }
        }
    }

    // MARK: 칸 자리

    /// 산책로가 S자로 구불구불 내려가요. 이웃한 칸끼리 좌우로 충분히 비켜서, 이번 칸 위의 말풍선이 앞 칸을 가리지 않아요.
    private static let slotX: [CGFloat] = [0.50, 0.74, 0.50, 0.26]
    private static let letterX: CGFloat = 0.56

    private func center(of index: Int) -> CGPoint {
        let x = index <= Cycle.slotsPerBook ? Self.slotX[(index - 1) % Self.slotX.count] : Self.letterX
        return CGPoint(x: width * x, y: topPad + spacing * CGFloat(index - 1))
    }

    private func globalPoint(of index: Int) -> CGPoint {
        let c = center(of: index)
        return CGPoint(x: frameBox.rect.minX + c.x, y: frameBox.rect.minY + c.y)
    }

    private var lastFilled: Int {
        path.slots.compactMap { slot -> Int? in
            if case .filled = slot.state { return slot.number } else { return nil }
        }.max() ?? 0
    }

    // MARK: 구불구불한 길 (기본)

    private var windingPath: some View {
        ZStack(alignment: .topLeading) {
            FieldScenery(width: width, height: height, decor: decor, point: { x, index in
                CGPoint(x: width * x, y: topPad + spacing * index)
            })
            walkway
            trail
            walked
            if decor.contains(.butterflies) {
                FieldButterflies(width: width, height: height, point: { x, index in
                    CGPoint(x: width * x, y: topPad + spacing * index)
                })
                .transition(.opacity)
            }

            if selected != nil {
                // 칸 말풍선이 열려 있을 때 빈 들판을 누르면 닫혀요. (칸보다 아래에 깔아서, 같은 칸을 다시 누르면 그 칸이 눌리며 닫혀요)
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { closeBubble() }
            }

            ForEach(path.slots) { slot in
                slotNode(slot)
                    .position(center(of: slot.number))
            }

            // 스크롤 기준점 (보이지 않아요)
            ForEach(1...Cycle.slotsPerBook, id: \.self) { n in
                Color.clear
                    .frame(width: 1, height: 1)
                    .position(center(of: n))
                    .id(Self.anchorID(n))
                    .accessibilityHidden(true)
            }

            letterNode
                .position(center(of: letterIndex))

            // 칸마다 말풍선 자리를 늘 두고, 그 안에서 말풍선만 나타났다 사라져요. (꼬리 끝을 기준으로 커지고 작아져요)
            ForEach(1...letterIndex, id: \.self) { index in
                bubbleSpot(index)
                    .zIndex(10)
            }
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frameBox.rect = $0 }
        // 칸이 박힐 때 길 전체가 살짝 흔들려요.
        .keyframeAnimator(initialValue: CGFloat(0), trigger: stampToken) { view, dx in
            view.offset(x: dx)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(0, duration: 0.2)
                LinearKeyframe(-3, duration: 0.04)
                LinearKeyframe(3, duration: 0.05)
                LinearKeyframe(-1.5, duration: 0.05)
                LinearKeyframe(0, duration: 0.06)
            }
        }
    }

    /// 칸과 칸을 잇는 곡선
    private func segment(_ a: CGPoint, _ b: CGPoint, into p: inout Path) {
        let dy = b.y - a.y
        p.addCurve(to: b, control1: CGPoint(x: a.x, y: a.y + dy * 0.55),
                   control2: CGPoint(x: b.x, y: b.y - dy * 0.55))
    }

    private func route(through indices: ClosedRange<Int>) -> Path {
        var p = Path()
        let points = indices.map { center(of: $0) }
        guard let first = points.first else { return p }
        p.move(to: first)
        for (a, b) in zip(points, points.dropFirst()) { segment(a, b, into: &p) }
        return p
    }

    /// 흙길 — 들판 위쪽에서 들어와 편지까지 이어져요.
    private var walkway: some View {
        Path { p in
            let entry = CGPoint(x: center(of: 1).x, y: 24)
            p.move(to: entry)
            p.addLine(to: center(of: 1))
            p.addPath(route(through: 1...letterIndex))
        }
        .stroke(Palette.sand.opacity(0.42), style: StrokeStyle(lineWidth: 30, lineCap: .round, lineJoin: .round))
        .accessibilityHidden(true)
    }

    private let dots = StrokeStyle(lineWidth: 6, lineCap: .round, dash: [0.1, 13])

    /// 앞으로 갈 길 — 옅은 점선
    private var trail: some View {
        route(through: 1...letterIndex)
            .stroke(Palette.sandShade.opacity(0.55), style: dots)
            .accessibilityHidden(true)
    }

    /// 걸어온 길 — 채운 칸 사이의 진한 점선. 새로 박힌 칸으로 가는 마지막 구간은 차오르듯 채워져요.
    @ViewBuilder
    private var walked: some View {
        let k = lastFilled
        if k >= 2 {
            let full = route(through: 1...k)
            let pending = hiddenSlot == k || (stampSlot == k && fillProgress < 1)
            let end = pending ? trimEnd(upTo: k, progress: hiddenSlot == k ? 0 : fillProgress) : 1
            full
                .trim(from: 0, to: end)
                .stroke(Palette.soilInk, style: StrokeStyle(lineWidth: 7, lineCap: .round, dash: [0.1, 13]))
                .accessibilityHidden(true)
        }
    }

    /// 1번 칸부터 k번 칸까지의 길 중, (k-1 → k) 구간을 progress만큼 채웠을 때의 비율
    private func trimEnd(upTo k: Int, progress: Double) -> CGFloat {
        let lengths = (1..<k).map { length(from: center(of: $0), to: center(of: $0 + 1)) }
        let total = lengths.reduce(0, +)
        guard total > 0 else { return 1 }
        let before = lengths.dropLast().reduce(0, +)
        return CGFloat((before + (lengths.last ?? 0) * progress) / total)
    }

    /// 곡선 한 구간의 길이 (점 24개로 어림)
    private func length(from a: CGPoint, to b: CGPoint) -> Double {
        let dy = b.y - a.y
        let c1 = CGPoint(x: a.x, y: a.y + dy * 0.55), c2 = CGPoint(x: b.x, y: b.y - dy * 0.55)
        var total = 0.0
        var previous = a
        for i in 1...24 {
            let t = Double(i) / 24, u = 1 - t
            let x = u * u * u * a.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * b.x
            let y = u * u * u * a.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * b.y
            total += hypot(x - previous.x, y - previous.y)
            previous = CGPoint(x: x, y: y)
        }
        return total
    }

    // MARK: 칸

    @ViewBuilder
    private func slotNode(_ slot: BookPath.Slot) -> some View {
        switch slot.state {
        case .filled(let entry):
            ZStack {
                // 박히기 전에는 빈 자리만 보여요.
                if hiddenSlot == slot.number {
                    Circle()
                        .fill(Palette.surfaceSunken)
                        .frame(width: 62, height: 62)
                        .overlay(Circle().stroke(Palette.line, lineWidth: 2))
                }
                filledNode(slot, entry)
                    .opacity(hiddenSlot == slot.number ? 0 : 1)
                    .keyframeAnimator(initialValue: StampPose(),
                                      trigger: stampSlot == slot.number ? stampToken : -1) { view, pose in
                        view
                            .scaleEffect(pose.scale)
                            .scaleEffect(x: pose.squashX, y: pose.squashY, anchor: .bottom)
                            .offset(y: pose.lift)
                            .opacity(pose.opacity)
                    } keyframes: { _ in
                        KeyframeTrack(\.scale) {
                            LinearKeyframe(2.0, duration: 0.01)
                            CubicKeyframe(1.0, duration: 0.19)
                        }
                        KeyframeTrack(\.lift) {
                            LinearKeyframe(-54, duration: 0.01)
                            CubicKeyframe(0, duration: 0.19)
                        }
                        KeyframeTrack(\.opacity) {
                            LinearKeyframe(0, duration: 0.01)
                            LinearKeyframe(1, duration: 0.1)
                        }
                        KeyframeTrack(\.squashX) {
                            LinearKeyframe(1, duration: 0.2)
                            CubicKeyframe(1.22, duration: 0.07)
                            SpringKeyframe(1, duration: 0.45, spring: .bouncy)
                        }
                        KeyframeTrack(\.squashY) {
                            LinearKeyframe(1, duration: 0.2)
                            CubicKeyframe(0.8, duration: 0.07)
                            SpringKeyframe(1, duration: 0.45, spring: .bouncy)
                        }
                    }
                if stampSlot == slot.number {
                    DustPuff(trigger: stampToken)
                }
            }

        case .current:
            Button(action: onStart) {
                ZStack {
                    Circle()
                        .stroke(Palette.secondary, lineWidth: 7)
                        .frame(width: 92, height: 92)
                    Circle()
                        .fill(Palette.primary)
                        .frame(width: 76, height: 76)
                        .overlay {
                            Image(systemName: "camera.fill")
                                .font(.title2)
                                .foregroundStyle(Palette.onPrimary)
                        }
                }
                .contentShape(Circle())
            }
            .buttonStyle(CurrentNodeStyle())
            .overlay(alignment: .top) {
                StartTooltip(action: onStart)
                    .fixedSize()
                    .offset(y: -38)
            }
            .accessibilityLabel("다음 칸, 들여다보기")

        case .upcoming(let date):
            Button { toggle(slot.number) } label: {
                Circle()
                    .fill(Palette.surfaceSunken)
                    .frame(width: 62, height: 62)
                    .overlay {
                        Image(systemName: "leaf")
                            .font(.title3)
                            .foregroundStyle(Palette.textTertiary)
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(ChunkyCircleStyle(edge: Palette.line))
            .overlay(alignment: .bottom) {
                if let date {
                    Text(DateText.monthDay(date))
                        .font(Typo.label)
                        .foregroundStyle(Palette.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Palette.surface.opacity(0.85), in: Capsule())
                        .fixedSize()
                        .offset(y: 26)
                }
            }
            .accessibilityLabel(date.map { "\(slot.number)번째 칸, \(DateText.short($0))부터" } ?? "\(slot.number)번째 칸")
        }
    }

    private func filledNode(_ slot: BookPath.Slot, _ entry: Entry) -> some View {
        Button { toggle(slot.number) } label: {
            StoredPhoto(data: entry.photoData, id: entry.persistentModelID, maxPoints: 64) {
                ZStack {
                    entry.emotion.group.wash
                    Image(systemName: "leaf.fill").foregroundStyle(entry.emotion.group.ink)
                }
            }
            .frame(width: 58, height: 58)
            .clipShape(Circle())
            .padding(4)
            .background(Circle().fill(entry.emotion.group.ink))
            .contentShape(Circle())
        }
        .buttonStyle(ChunkyCircleStyle(edge: entry.emotion.group.ink, darken: 0.25))
        .accessibilityLabel("\(slot.number)번째 칸, \(DateText.short(entry.date)), \(entry.emotion.label)")
    }

    // MARK: 편지

    @ViewBuilder
    private var letterNode: some View {
        switch path.letter {
        case .arrived(let letter):
            Button { onOpenLetter(letter) } label: {
                VStack(spacing: 8) {
                    WigglingEnvelope(active: !reduceMotion)
                        .frame(width: 80)
                    Text(letter.openedAt == nil ? "편지가 왔어요" : "이어서 읽기")
                        .font(Typo.label)
                        .foregroundStyle(Palette.accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.94))
            .accessibilityLabel("\(Josa.attach(plantName, "이", "가")) 가져온 편지 열기")

        case .sealed(_, let days):
            Button { toggle(letterIndex) } label: {
                VStack(spacing: 8) {
                    Envelope()
                        .frame(width: 70)
                        .rotationEffect(.degrees(-4))
                    Text(days == 0 ? "편지 · 오늘" : "편지 · \(days)일 뒤")
                        .font(Typo.label)
                        .foregroundStyle(Palette.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.94))
            .accessibilityLabel(days == 0 ? "맡겨 둔 편지, 오늘 도착" : "맡겨 둔 편지, \(days)일 뒤 도착")

        case .none:
            Button(action: onWriteLetter) {
                VStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(Palette.textTertiary, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        .frame(width: 70, height: 47)
                        .overlay {
                            Image(systemName: "envelope")
                                .foregroundStyle(Palette.textTertiary)
                        }
                    Text("편지 맡기기")
                        .font(Typo.label)
                        .foregroundStyle(Palette.brand)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.94))
        }
    }

    // MARK: 칸 말풍선

    /// 듀오링고의 레슨 말풍선처럼 — 같은 칸을 다시 누르거나 빈 곳을 누르면 부드럽게 작아지며 사라져요.
    private func toggle(_ index: Int) {
        withAnimation(Motion.standard) { selected = selected == index ? nil : index }
    }

    private func closeBubble() {
        withAnimation(Motion.standard) { selected = nil }
    }

    /// 나타날 때는 꼬리 끝에서 통 튀어나오고(스프링), 사라질 때는 짧게 작아지며 흐려져요.
    private func bubbleTransition(_ anchor: UnitPoint) -> AnyTransition {
        guard !reduceMotion else { return .opacity.animation(Motion.reduced) }
        return .asymmetric(
            insertion: .scale(scale: 0.4, anchor: anchor).combined(with: .opacity)
                .animation(.spring(response: 0.38, dampingFraction: 0.64)),
            removal: .scale(scale: 0.75, anchor: anchor).combined(with: .opacity)
                .animation(.easeIn(duration: 0.22))
        )
    }

    /// 칸 아래(편지는 위)의 말풍선 자리. 꼬리는 칸 가운데를 가리켜요.
    private func bubbleSpot(_ index: Int) -> some View {
        let node = center(of: index)
        let bubbleWidth = min(268, width - 8)
        let left = min(max(node.x - bubbleWidth / 2, 4), width - bubbleWidth - 4)
        let tailAt = (node.x - left) / bubbleWidth
        let above = index == letterIndex
        return ZStack(alignment: above ? .bottomLeading : .topLeading) {
            if selected == index {
                SlotBubble(tail: above ? .bottom : .top, tailAt: tailAt, accent: accent(for: index)) {
                    bubbleContent(for: index)
                }
                .frame(width: bubbleWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .transition(bubbleTransition(UnitPoint(x: tailAt, y: above ? 1 : 0)))
            }
        }
        .frame(width: bubbleWidth, height: above ? max(node.y - 42, 0) : nil,
               alignment: above ? .bottomLeading : .topLeading)
        .offset(x: left, y: above ? 0 : node.y + 40)
    }

    private func accent(for index: Int) -> Color {
        if let slot = path.slots.first(where: { $0.number == index }), case .filled(let entry) = slot.state {
            return entry.emotion.group.ink
        }
        return Palette.line
    }

    @ViewBuilder
    private func bubbleContent(for index: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if index == letterIndex, case .sealed(let letter, _) = path.letter {
                SectionLabel("맡겨 둔 편지")
                Text("\(DateText.short(letter.arrivesAt))에 \(Josa.attach(plantName, "이", "가")) 가져와요")
                    .font(Typo.body)
                    .foregroundStyle(Palette.text)
                Text("그사이 들여다보기를 쉬어도 편지는 와요.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
            } else if let slot = path.slots.first(where: { $0.number == index }) {
                switch slot.state {
                case .filled(let entry):
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(slot.number)번째 칸")
                            .font(Typo.headline)
                            .foregroundStyle(Palette.text)
                        Spacer(minLength: 8)
                        Text(DateText.short(entry.date))
                            .font(Typo.caption)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    EmotionTag(emotion: entry.emotion)
                    if let mood = entry.plantMood {
                        Text("\(plantName) · \(mood.text)")
                            .font(Typo.caption)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    if !entry.line.isEmpty {
                        Text(entry.line)
                            .font(.callout)
                            .foregroundStyle(Palette.text)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // 칸처럼 두툼한 버튼 — 누르면 내려갔다 올라오고, 책 화면이 이 버튼에서 커지며 열려요.
                    Button(action: onOpenBook) {
                        Label("이 권 펼쳐 보기", systemImage: "book.fill")
                            .font(Typo.headline)
                            .foregroundStyle(entry.emotion.group.onInk)
                            .frame(maxWidth: .infinity, minHeight: 46)
                    }
                    .buttonStyle(ChunkyButtonStyle(face: entry.emotion.group.ink,
                                                   edge: entry.emotion.group.ink.darkened(0.3), depth: 4))
                    .bookZoomSource(BookZoom.path, in: zoomNamespace)
                    .padding(.top, 4)
                case .upcoming(let date):
                    SectionLabel("\(slot.number)번째 칸")
                    Text(date.map { "\(DateText.short($0))부터 꽂을 수 있어요" } ?? "들여다볼 때마다 한 칸씩 채워져요")
                        .font(Typo.body)
                        .foregroundStyle(Palette.text)
                case .current:
                    EmptyView()
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: 큰 글자일 때 — 한 줄로

    private var straightPath: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(path.slots) { slot in
                HStack(spacing: 14) {
                    slotNode(slot)
                        .frame(width: 92)
                    straightCaption(slot)
                }
            }
            HStack(spacing: 14) {
                letterNode.frame(width: 92)
                Spacer(minLength: 0)
            }
        }
        .padding(.top, 40)
    }

    @ViewBuilder
    private func straightCaption(_ slot: BookPath.Slot) -> some View {
        switch slot.state {
        case .filled(let entry):
            VStack(alignment: .leading, spacing: 4) {
                Text(DateText.short(entry.date)).font(Typo.body).foregroundStyle(Palette.text)
                EmotionTag(emotion: entry.emotion)
            }
        case .current:
            Button("들여다보기", action: onStart).buttonStyle(QuietButtonStyle())
        case .upcoming(let date):
            Text(date.map { "\(DateText.short($0))부터" } ?? "")
                .font(Typo.body)
                .foregroundStyle(Palette.textSecondary)
        }
    }
}

/// 칸이 박힐 때의 자세
private struct StampPose {
    var scale: CGFloat = 1
    var squashX: CGFloat = 1
    var squashY: CGFloat = 1
    var lift: CGFloat = 0
    var opacity: Double = 1
}

/// 칸이 땅에 닿는 순간 사방으로 퍼지는 흙먼지
private struct DustPuff: View {
    var trigger: Int

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .keyframeAnimator(initialValue: Double(0), trigger: trigger) { _, q in
                ZStack {
                    ForEach(0..<8, id: \.self) { i in
                        let angle = Double(i) / 8 * 2 * .pi + 0.3
                        let reach = 34 + 22 * q
                        Circle()
                            .fill(Palette.sand)
                            .frame(width: 9 - 5 * q, height: 9 - 5 * q)
                            .offset(x: cos(angle) * reach, y: sin(angle) * reach * 0.55 + 18)
                            .opacity(q > 0 && q < 1 ? (1 - q) * 0.9 : 0)
                    }
                }
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(0, duration: 0.2)
                    CubicKeyframe(1, duration: 0.55)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - 들판

/// 산책로가 지나는 들판 — 풀, 꽃, 나무, 덤불, 벤치. 칸과 편지를 비켜 자리 잡아요. (움직이지 않는 그림이라 배터리를 쓰지 않아요)
private struct FieldScenery: View {
    let width: CGFloat
    let height: CGFloat
    /// 씨앗으로 들인 들판 꾸밈
    var decor: Set<DecorItem> = []
    /// (가로 비율, 칸 번호 단위의 세로 위치) → 화면 좌표
    let point: (CGFloat, CGFloat) -> CGPoint

    private enum Kind { case tree, bush, flowers, grass, bench }

    /// 칸 자리(0.50·0.74·0.50·0.26, 편지 0.56)를 비켜서 놓았어요.
    private static let items: [(x: CGFloat, y: CGFloat, kind: Kind)] = [
        (0.15, 0.95, .tree), (0.87, 2.8, .bush), (0.18, 4.4, .bush), (0.86, 3.95, .bench),
        (0.86, 0.15, .flowers), (0.28, 2.15, .flowers), (0.9, 1.75, .flowers), (0.12, 3.72, .flowers), (0.78, 4.6, .flowers),
        (0.3, 0.2, .grass), (0.86, 1.1, .grass), (0.1, 1.95, .grass), (0.66, 3.25, .grass), (0.36, 3.85, .grass),
        (0.93, 3.4, .grass), (0.3, 4.65, .grass), (0.62, 0.55, .grass)
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Palette.secondary, Palette.leafWash],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: width, height: height)
            ForEach(Array(Self.items.enumerated()), id: \.offset) { _, item in
                decoration(item.kind)
                    .position(point(item.x, item.y))
            }

            // 씨앗으로 들인 꾸밈 — 정해진 자리에 생겨요.
            if decor.contains(.dandelions) {
                FieldDecorArt.dandelions.position(point(0.14, 0.3)).transition(.scale.combined(with: .opacity))
            }
            if decor.contains(.pond) {
                FieldDecorArt.pond.position(point(0.79, 3.27)).transition(.scale.combined(with: .opacity))
            }
            if decor.contains(.birdhouse) {
                FieldDecorArt.birdhouse.position(point(0.34, 1.3)).transition(.scale(scale: 0.3, anchor: .bottom).combined(with: .opacity))
            }
            if decor.contains(.flowerArch) {
                FieldDecorArt.flowerArch.position(point(0.5, -0.44)).transition(.scale(scale: 0.3, anchor: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func decoration(_ kind: Kind) -> some View {
        switch kind {
        case .tree:
            VStack(spacing: -6) {
                ZStack {
                    Circle().fill(Palette.leafDeep).frame(width: 40, height: 40).offset(x: -10, y: 6)
                    Circle().fill(Palette.leaf).frame(width: 46, height: 46)
                    Circle().fill(Palette.leafLight).frame(width: 30, height: 30).offset(x: 12, y: 8)
                }
                RoundedRectangle(cornerRadius: 2).fill(Palette.sandShade).frame(width: 8, height: 22)
            }
        case .bush:
            ZStack {
                Circle().fill(Palette.leaf).frame(width: 26, height: 26).offset(x: -10, y: 2)
                Circle().fill(Palette.leafLight).frame(width: 30, height: 30)
                Circle().fill(Palette.leaf).frame(width: 22, height: 22).offset(x: 13, y: 4)
            }
        case .flowers:
            HStack(alignment: .bottom, spacing: 5) {
                flower(Palette.blossom)
                flower(Palette.sparkle).offset(y: -6)
                flower(.white.opacity(0.9))
            }
        case .grass:
            Path { p in
                p.move(to: CGPoint(x: 2, y: 12)); p.addQuadCurve(to: CGPoint(x: 0, y: 2), control: CGPoint(x: 0, y: 7))
                p.move(to: CGPoint(x: 6, y: 12)); p.addQuadCurve(to: CGPoint(x: 7, y: 0), control: CGPoint(x: 5, y: 6))
                p.move(to: CGPoint(x: 10, y: 12)); p.addQuadCurve(to: CGPoint(x: 13, y: 3), control: CGPoint(x: 12, y: 8))
            }
            .stroke(Palette.leafInk.opacity(0.75), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            .frame(width: 14, height: 12)
        case .bench:
            VStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 2).fill(Palette.sand).frame(width: 34, height: 5)
                RoundedRectangle(cornerRadius: 2).fill(Palette.sand).frame(width: 38, height: 5)
                HStack(spacing: 22) {
                    Rectangle().fill(Palette.sandShade).frame(width: 3, height: 9)
                    Rectangle().fill(Palette.sandShade).frame(width: 3, height: 9)
                }
            }
        }
    }

    private func flower(_ color: Color) -> some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                Ellipse().fill(color).frame(width: 4, height: 6).offset(y: -3).rotationEffect(.degrees(Double(i) * 72))
            }
            Circle().fill(Palette.blossomCenter).frame(width: 3.5, height: 3.5)
        }
        .frame(width: 12, height: 12)
    }
}

// MARK: - 작은 부품

/// 이번 칸 위에 살랑 떠 있는 "들여다보기" 말풍선 (듀오링고의 '시작' 말풍선)
private struct StartTooltip: View {
    var action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var float = false

    var body: some View {
        Button(action: action) {
            Text("들여다보기")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Palette.brand)
                .padding(.horizontal, 13)
                .padding(.top, 6)
                .padding(.bottom, 6 + 6)
                .background {
                    BubbleShape(tail: .bottom, tailAt: 0.5, tailSize: 6, radius: 11).fill(Palette.surface)
                    BubbleShape(tail: .bottom, tailAt: 0.5, tailSize: 6, radius: 11).stroke(Palette.secondaryEdge, lineWidth: 2)
                }
        }
        .buttonStyle(PressableStyle(scale: 0.95))
        .offset(y: float ? -4 : 0)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { float = true }
        }
        .accessibilityHidden(true)
    }
}

/// 이번 칸 버튼 — 두툼하게 눌려요.
private struct CurrentNodeStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        PressTracker(isPressed: configuration.isPressed) { pressed in
            configuration.label
                .background {
                    Circle().fill(Palette.primaryEdge).frame(width: 76, height: 76).offset(y: 6)
                }
                .offset(y: pressed && !reduceMotion ? 5 : 0)
                .opacity(pressed && reduceMotion ? 0.75 : 1)
        }
    }
}

/// 도착한 편지 — 몇 초에 한 번 살랑 흔들리며 열어 달라고 해요. (재촉하지 않게, 작고 느리게)
private struct WigglingEnvelope: View {
    var active: Bool

    var body: some View {
        if active {
            Envelope(seal: Palette.accent)
                .phaseAnimator([0.0, -6, 5, -3, 0, 0, 0, 0]) { view, angle in
                    view.rotationEffect(.degrees(angle), anchor: .bottom)
                } animation: { _ in .easeInOut(duration: 0.28) }
        } else {
            Envelope(seal: Palette.accent)
        }
    }
}

/// 칸 말풍선 — 꼬리가 칸을 가리키고, 아래로 짙은 면이 살짝 보이는 두툼한 말풍선이에요.
private struct SlotBubble<Content: View>: View {
    var tail: Edge
    var tailAt: CGFloat
    /// 테두리와 아래 면의 색 (기록한 칸은 그 주의 마음 색)
    var accent: Color
    @ViewBuilder var content: Content

    private let tailSize: CGFloat = 10

    var body: some View {
        content
            .padding(.horizontal, 14)
            .padding(.top, 13 + (tail == .top ? tailSize : 0))
            .padding(.bottom, 14 + (tail == .bottom ? tailSize : 0))
            .background {
                let shape = BubbleShape(tail: tail, tailAt: tailAt, tailSize: tailSize, radius: 16)
                shape.fill(accent).offset(y: 3)
                shape.fill(Palette.surface)
                shape.stroke(accent, lineWidth: 2)
            }
            .padding(.bottom, 3)
    }
}

/// 스크롤 중에 다시 그리지 않고 좌표만 담아 두는 상자
private final class FrameBox {
    var rect: CGRect = .zero
}

// MARK: - 들판 꾸밈 (씨앗으로 들여요)

enum FieldDecorArt {
    /// 민들레 — 노란 꽃 둘과 홀씨 하나
    static var dandelions: some View {
        HStack(alignment: .bottom, spacing: 7) {
            dandelion(head: Color(hex: 0xF5C842), height: 16)
            dandelion(head: Color(hex: 0xF7D25A), height: 22)
            puff
        }
    }

    private static func dandelion(head: Color, height: CGFloat) -> some View {
        VStack(spacing: 0) {
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    Capsule().fill(head).frame(width: 3, height: 6).offset(y: -4).rotationEffect(.degrees(Double(i) * 45))
                }
                Circle().fill(Color(hex: 0xE3A72F)).frame(width: 5, height: 5)
            }
            .frame(width: 14, height: 14)
            Rectangle().fill(Palette.leafInk).frame(width: 1.6, height: height)
        }
    }

    private static var puff: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.95), lineWidth: 1).frame(width: 13, height: 13)
                ForEach(0..<8, id: \.self) { i in
                    Rectangle().fill(Color.white.opacity(0.9)).frame(width: 1, height: 6).offset(y: -3).rotationEffect(.degrees(Double(i) * 45))
                }
            }
            Rectangle().fill(Palette.leafInk).frame(width: 1.6, height: 26)
        }
    }

    /// 작은 연못 — 연잎 둘과 분홍 꽃
    static var pond: some View {
        ZStack {
            Ellipse().fill(Color(hex: 0x8FC3D6)).frame(width: 78, height: 36)
            Ellipse().stroke(Color(hex: 0x6AA6BD), lineWidth: 2).frame(width: 78, height: 36)
            Ellipse().fill(Color.white.opacity(0.35)).frame(width: 30, height: 5).offset(x: -14, y: -9)
            lilyPad.offset(x: 14, y: 3)
            lilyPad.scaleEffect(0.7).offset(x: -18, y: 6)
            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    Ellipse().fill(Palette.blossom).frame(width: 4, height: 7).offset(y: -3).rotationEffect(.degrees(Double(i) * 72))
                }
                Circle().fill(Palette.blossomCenter).frame(width: 3, height: 3)
            }
            .offset(x: 18, y: 0)
        }
    }

    private static var lilyPad: some View {
        Circle()
            .trim(from: 0.06, to: 0.94)
            .fill(Palette.leaf)
            .frame(width: 16, height: 11)
            .rotationEffect(.degrees(-20))
    }

    /// 새집 — 기둥 위의 작은 집과 지붕에 앉은 새
    static var birdhouse: some View {
        VStack(spacing: 0) {
            ZStack {
                // 지붕
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 12)); p.addLine(to: CGPoint(x: 15, y: 0)); p.addLine(to: CGPoint(x: 30, y: 12)); p.closeSubpath()
                }
                .fill(Palette.accent.opacity(0.85))
                .frame(width: 30, height: 12)
                .offset(y: -15)
                // 집
                RoundedRectangle(cornerRadius: 2).fill(Palette.sand).frame(width: 24, height: 20)
                Circle().fill(Color(hex: 0x4A3324)).frame(width: 7, height: 7).offset(y: -1)
                // 새
                ZStack {
                    Ellipse().fill(Color(hex: 0x6E9FCB)).frame(width: 11, height: 8)
                    Circle().fill(Color(hex: 0x6E9FCB)).frame(width: 6, height: 6).offset(x: 5, y: -3)
                    Circle().fill(Palette.face).frame(width: 1.6, height: 1.6).offset(x: 6, y: -3.5)
                    Path { p in p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 3, y: 1)); p.addLine(to: CGPoint(x: 0, y: 2)) }
                        .fill(Color(hex: 0xF2A65A)).frame(width: 3, height: 2).offset(x: 9.5, y: -3)
                }
                .offset(x: 7, y: -24)
            }
            .frame(width: 32, height: 30)
            Rectangle().fill(Palette.sandShade).frame(width: 4, height: 26)
        }
        .offset(y: -20)
    }

    /// 꽃 아치 — 산책로 입구에 걸친 둥근 문
    static var flowerArch: some View {
        ZStack {
            Circle()
                .trim(from: 0.5, to: 1)
                .stroke(Palette.leafDeep, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .frame(width: 56, height: 56)
                .offset(y: 8)
            // 기둥
            HStack(spacing: 51) {
                Rectangle().fill(Palette.leafDeep).frame(width: 5, height: 26)
                Rectangle().fill(Palette.leafDeep).frame(width: 5, height: 26)
            }
            .offset(y: 21)
            // 꽃
            ForEach(0..<7, id: \.self) { i in
                let a = Double.pi * (1 + Double(i) / 6)
                Circle()
                    .fill(i.isMultiple(of: 2) ? Palette.blossom : Palette.sparkle)
                    .frame(width: 7, height: 7)
                    .offset(x: cos(a) * 28, y: sin(a) * 28 + 8)
            }
        }
        .frame(width: 66, height: 52)
    }
}

/// 나비 두 마리 — 산책로 위를 천천히 맴돌아요. 화면 밖·동작 줄이기에서는 멈춰요.
private struct FieldButterflies: View {
    let width: CGFloat
    let height: CGFloat
    let point: (CGFloat, CGFloat) -> CGPoint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isOnScreen = false

    private var running: Bool { !reduceMotion && isOnScreen && scenePhase == .active }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !running)) { context in
            let t = running ? context.date.timeIntervalSinceReferenceDate : 0
            Canvas { ctx, _ in
                draw(&ctx, around: point(0.8, 1.9), t: t, phase: 0, color: Color(hex: 0xF2A65A))
                draw(&ctx, around: point(0.22, 2.55), t: t * 0.9, phase: 2.1, color: Color(hex: 0x9CC9F0))
            }
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
    }

    private func draw(_ ctx: inout GraphicsContext, around c: CGPoint, t: Double, phase: Double, color: Color) {
        let x = c.x + cos(t * 0.6 + phase) * 34 + sin(t * 1.3 + phase) * 8
        let y = c.y + sin(t * 0.9 + phase) * 18
        let flap = 0.35 + 0.65 * abs(sin(t * 11 + phase))
        var b = ctx
        b.translateBy(x: x, y: y)
        b.rotate(by: .radians(cos(t * 0.6 + phase) * 0.3))
        for side in [-1.0, 1.0] {
            var w = b
            w.scaleBy(x: side * flap, y: 1)
            w.fill(Path(ellipseIn: CGRect(x: 0, y: -7, width: 8, height: 8)), with: .color(color))
            w.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: 6, height: 6)), with: .color(color.opacity(0.8)))
        }
        b.fill(Path(roundedRect: CGRect(x: -1, y: -5, width: 2, height: 10), cornerRadius: 1), with: .color(Palette.face))
    }
}
