import SwiftUI

// MARK: - 완성된 한 권 넘겨 보기

/// 권을 책처럼 넘겨 봐요. (완성된 권도, 채우는 중인 권도 — 채우는 중이면 지금까지 채운 주까지만 장이 있어요)
/// - 제목이 적힌 표지가 먼저 보이고, 잠시 뒤 표지가 책등을 축으로 왼쪽으로 넘어가며 책이 펼쳐져요.
/// - 펼친 두 쪽에는 한 칸(한 번의 들여다보기)만 있어요. 왼쪽은 그날의 식물 사진, 오른쪽은 식물 상태·돌봄·마음과 한 줄.
/// - 오른쪽 장을 끌거나 누르면 종이가 넘어가요. 처음에는 장 모서리가 살짝 들려 넘겨 보라고 알려 줘요.
/// - 네 주 뒤에는 이 권과 함께 맡긴 편지, 그리고 마지막 장이 있어요.
/// - '동작 줄이기'에서는 넘어가는 움직임 없이 바로 다음 장이 보여요.
struct BookReader: View {
    let plant: Plant
    let book: Book
    /// 칸 순서대로
    let entries: [Entry]
    let letters: [Letter]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 지금 넘기고 있는(넘기지 않을 때는 오른쪽에 놓인) 장의 번호. 0이면 책이 덮여 있어요.
    @State private var leaf = 0
    /// 그 장이 넘어간 정도 — 0: 오른쪽에 놓임, 1: 왼쪽으로 넘어감
    @State private var progress: Double = 0
    @State private var turning = false
    @State private var dragging: DragTurn?
    /// 한 번이라도 직접 넘겼는지 (넘기면 안내를 거둬요)
    @State private var turnedByHand = false
    @State private var turnCount = 0
    @State private var readingLetter: Letter?

    private enum DragTurn { case forward, backward }

    // MARK: 장 구성

    /// 종이 한 장 = 앞면(오른쪽 쪽) + 뒷면(넘긴 뒤 왼쪽 쪽)
    private struct Leaf {
        let front: BookPage
        let back: BookPage
    }

    private enum BookPage {
        case cover
        case photo(Int)     // entries 안의 순서
        case record(Int)
        case letter
        case end
        case blank
    }

    /// 표지(안쪽에 첫 주 사진) → 주마다 [기록 | 다음 주 사진] → 마지막 주 기록 뒤에 편지 → 마지막 장
    private var leaves: [Leaf] {
        var list = [Leaf(front: .cover, back: entries.isEmpty ? .letter : .photo(0))]
        for index in entries.indices {
            list.append(Leaf(front: .record(index), back: index + 1 < entries.count ? .photo(index + 1) : .letter))
        }
        list.append(Leaf(front: .end, back: .blank))
        return list
    }

    /// 마지막 장(편지 | 끝)이 펼쳐진 상태의 번호. 마지막 장은 더 넘기지 않아요.
    private var lastLeaf: Int { leaves.count - 1 }

    private var title: String { book.title(plantName: plant.name) }
    private var span: String {
        "\(DateText.monthDay(book.startedAt)) – \(DateText.monthDay(book.completedAt ?? entries.last?.date ?? book.startedAt))"
    }
    private var readLetter: Letter? { letters.first { $0.openedAt != nil } }
    private var sealedLetter: Letter? { letters.first { $0.openedAt == nil } }

    /// 표지 천의 색 — 이 권에서 가장 자주 고른 마음의 책 색 (같으면 먼저 고른 쪽)
    private var cloth: Color {
        let groups = entries.map(\.emotion.group)
        let top = groups.max { a, b in
            let ca = groups.filter { $0 == a }.count, cb = groups.filter { $0 == b }.count
            return ca != cb ? ca < cb : (groups.firstIndex(of: a) ?? 0) > (groups.firstIndex(of: b) ?? 0)
        }
        return top?.ink ?? Palette.leafInk
    }

    // MARK: 화면

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 6)
            GeometryReader { geo in
                let pageW = min((geo.size.width - 20) / 2, 250)
                let pageH = min(pageW * 1.95, geo.size.height - 24)
                bookView(pageW: pageW, pageH: pageH)
                    .frame(width: geo.size.width, height: geo.size.height)
            }
            controls
                .padding(.bottom, 12)
        }
        .sensoryFeedback(.selection, trigger: turnCount)
        .task {
            // 표지를 잠깐 보여 준 뒤 스스로 펼쳐져요.
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled, leaf == 0, !turning else { return }
            turnForward(duration: 1.0, byHand: false)
        }
        .task(id: leaf) { await peekHint() }
        .sheet(item: $readingLetter) { letter in
            ScrollView {
                LetterSheet {
                    SectionLabel("이 권과 함께 맡겼던 편지 · \(DateText.monthDay(letter.arrivesAt)) 도착")
                    Text(letter.fullText)
                        .font(Typo.letter)
                        .foregroundStyle(Palette.text)
                        .lineSpacing(8)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
            .background(PaperBackground())
            .presentationDetents([.medium, .large])
        }
    }

    /// 펼친 뒤에만 위에 제목을 작게 (덮여 있을 때는 표지에 있어요)
    private var header: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(Typo.headline)
                .foregroundStyle(Palette.text)
            Text("\(book.number)권 · \(span)")
                .font(Typo.caption)
                .foregroundStyle(Palette.textSecondary)
        }
        .multilineTextAlignment(.center)
        .opacity(leaf == 0 ? progress : 1)
        .accessibilityHidden(true)
    }

    // MARK: 책

    private func bookView(pageW: CGFloat, pageH: CGFloat) -> some View {
        // 덮여 있을 때는 표지가 가운데 오도록 책을 왼쪽으로 반 쪽 옮겨 둬요. 펼쳐지는 만큼 제자리로.
        let openness = leaf == 0 ? progress : 1
        let shift = -pageW / 2 * (1 - openness)
        let pages = leaves
        return ZStack {
            // 책 그림자와 종이 두께 — 펼친 만큼 왼쪽에도 생겨요. (모든 장보다 아래)
            Group {
                Rectangle()
                    .fill(Palette.paper)
                    .frame(width: pageW * (1 + openness), height: pageH)
                    .shadow(color: .black.opacity(0.18), radius: 12, y: 8)
                    .offset(x: pageW / 2 * (1 - openness))
                pageEdges(pageW: pageW, pageH: pageH, left: false)
                pageEdges(pageW: pageW, pageH: pageH, left: true)
                    .opacity(openness)
            }
            .zIndex(-1000)

            ForEach(pages.indices, id: \.self) { i in
                let p = i < leaf ? 1 : (i == leaf ? progress : 0)
                FlippingLeaf(progress: p) {
                    page(pages[i].front, side: .right, width: pageW)
                } back: {
                    page(pages[i].back, side: .left, width: pageW)
                }
                .frame(width: pageW, height: pageH)
                .offset(x: pageW / 2)
                // 왼쪽에 쌓인 장은 나중에 넘긴 것이 위, 오른쪽은 앞 장이 위, 넘기는 장은 맨 위
                .zIndex(i < leaf ? Double(i) : (i == leaf ? 100 : Double(-i)))
                .accessibilityHidden(true)
            }
        }
        .frame(width: pageW * 2, height: pageH)
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { location in
            guard !turning else { return }
            if leaf == 0 || location.x > pageW { turnForward() } else { turnBackward() }
        }
        .gesture(dragGesture(pageW: pageW))
        .offset(x: shift)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spreadDescription)
        .accessibilityHint("위나 아래로 쓸어 장을 넘겨요")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: turnForward()
            case .decrement: turnBackward()
            @unknown default: break
            }
        }
        .accessibilityActions {
            if leaf == lastLeaf, let readLetter {
                Button("편지 전체 읽기") { readingLetter = readLetter }
            }
            if leaf > 0 {
                Button("표지로 돌아가기") { backToCover() }
            }
        }
    }

    /// 쪽 바깥으로 살짝 보이는 종이 묶음의 두께
    private func pageEdges(pageW: CGFloat, pageH: CGFloat, left: Bool) -> some View {
        ZStack {
            ForEach(0..<3, id: \.self) { n in
                let d = CGFloat(3 - n) * 1.6
                PageShape(side: left ? .left : .right)
                    .fill(Palette.paper)
                    .overlay(PageShape(side: left ? .left : .right).stroke(Palette.line, lineWidth: 0.8))
                    .frame(width: pageW, height: pageH)
                    .offset(x: left ? -d : d, y: d)
            }
        }
        .offset(x: left ? -pageW / 2 : pageW / 2)
    }

    // MARK: 넘기기

    private func turnForward(duration: Double = 0.7, byHand: Bool = true) {
        guard !turning, leaf < lastLeaf else { return }
        if byHand { turnedByHand = true }
        if reduceMotion {
            leaf += 1
            progress = 0
            turnCount += 1
            return
        }
        turning = true
        withAnimation(.easeInOut(duration: duration)) {
            progress = 1
        } completion: {
            settle(turnedForward: true)
        }
    }

    private func turnBackward(duration: Double = 0.7) {
        guard !turning, leaf > 0 else { return }
        turnedByHand = true
        if reduceMotion {
            leaf -= 1
            progress = 0
            turnCount += 1
            return
        }
        turning = true
        // 왼쪽에 넘어가 있던 장을 '넘기는 장'으로 잡은 뒤(모습은 그대로) 오른쪽으로 되넘겨요.
        withTransaction(Transaction(animation: nil)) {
            leaf -= 1
            progress = 1
        }
        withAnimation(.easeInOut(duration: duration)) {
            progress = 0
        } completion: {
            turning = false
            turnCount += 1
        }
    }

    /// 넘기는 장이 왼쪽에 닿으면, 그 장을 '넘긴 장'으로 내려놓고 다음 장을 잡아요. (모습은 그대로)
    private func settle(turnedForward: Bool) {
        withTransaction(Transaction(animation: nil)) {
            if progress >= 1 {
                leaf += 1
                progress = 0
            }
        }
        turning = false
        if turnedForward { turnCount += 1 }
    }

    private func backToCover() {
        turnedByHand = true
        Task { @MainActor in
            var guardCount = 0
            while leaf > 0, guardCount < 40 {
                guardCount += 1
                turnBackward(duration: 0.3)
                try? await Task.sleep(for: .seconds(reduceMotion ? 0.05 : 0.33))
            }
        }
    }

    /// 오른쪽 장을 손가락으로 끌면 그만큼 넘어가요. 놓으면 던진 방향과 속도를 보고 넘기거나 되돌아가요.
    private func dragGesture(pageW: CGFloat) -> some Gesture {
        let span = pageW * 1.6
        return DragGesture(minimumDistance: 10)
            .onChanged { value in
                if dragging == nil {
                    guard !turning, !reduceMotion,
                          abs(value.translation.width) > abs(value.translation.height) else { return }
                    if value.translation.width < 0, leaf < lastLeaf {
                        dragging = .forward
                    } else if value.translation.width > 0, leaf > 0 {
                        dragging = .backward
                        withTransaction(Transaction(animation: nil)) {
                            leaf -= 1
                            progress = 1
                        }
                    } else {
                        return
                    }
                    turning = true
                    turnedByHand = true
                }
                let dx = Double(value.translation.width / span)
                withTransaction(Transaction(animation: nil)) {
                    progress = dragging == .forward ? min(max(-dx, 0), 1) : min(max(1 - dx, 0), 1)
                }
            }
            .onEnded { value in
                guard let direction = dragging else { return }
                dragging = nil
                let dx = Double(value.predictedEndTranslation.width / span)
                let predicted = direction == .forward ? -dx : 1 - dx
                let toLeft = predicted > 0.5
                withAnimation(.spring(duration: 0.45, bounce: 0)) {
                    progress = toLeft ? 1 : 0
                } completion: {
                    // 앞으로 끝까지 넘겼거나, 뒤로 넘기다 그만둔 경우 모두 장이 왼쪽에 놓여요.
                    let completedBackward = direction == .backward && !toLeft
                    settle(turnedForward: direction == .forward && toLeft)
                    if completedBackward { turnCount += 1 }
                }
            }
    }

    /// 첫 주를 펼친 뒤 직접 넘기기 전까지, 몇 초마다 오른쪽 장 모서리가 살짝 들렸다 내려앉아요.
    private func peekHint() async {
        guard !reduceMotion, leaf == 1, !turnedByHand else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled, leaf == 1, !turning, !turnedByHand else { return }
            withAnimation(.easeOut(duration: 0.35)) { progress = 0.09 }
            try? await Task.sleep(for: .seconds(0.4))
            guard !turning, leaf == 1 else { return }
            withAnimation(.spring(duration: 0.55, bounce: 0.35)) { progress = 0 }
        }
    }

    // MARK: 아래 — 이전·다음, 지금 장

    private var controls: some View {
        HStack(spacing: 12) {
            turnButton("chevron.left", label: "이전 장", enabled: leaf > 0) { turnBackward() }
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                if leaf >= 1, !turnedByHand {
                    TurnHint()
                } else {
                    Text(spreadCaption)
                        .font(Typo.headline)
                        .foregroundStyle(Palette.text)
                        .contentTransition(.opacity)
                }
                HStack(spacing: 5) {
                    ForEach(0...lastLeaf, id: \.self) { n in
                        Capsule()
                            .fill(n == leaf ? Palette.primary : Palette.line)
                            .frame(width: n == leaf ? 16 : 6, height: 6)
                    }
                }
                .animation(Motion.standard, value: leaf)
                .accessibilityHidden(true)
            }
            .frame(minHeight: 52)
            Spacer(minLength: 0)
            turnButton("chevron.right", label: "다음 장", enabled: leaf < lastLeaf) { turnForward() }
        }
        .padding(.horizontal, 24)
    }

    private func turnButton(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.headline.weight(.bold))
                .foregroundStyle(Palette.onSecondary)
                .frame(width: 50, height: 50)
                .background(Palette.secondary, in: Circle())
        }
        .buttonStyle(ChunkyCircleStyle(edge: Palette.secondaryEdge, depth: 4))
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    private var spreadCaption: String {
        if leaf == 0 { return "표지" }
        if leaf <= entries.count { return "\(entries[leaf - 1].slot)번째 칸" }
        return book.isOpen ? "지금까지 채운 장" : "편지와 마지막 장"
    }

    private var spreadDescription: String {
        if leaf == 0 { return "표지. \(title). \(book.number)권, \(span)" }
        if leaf <= entries.count {
            let entry = entries[leaf - 1]
            var parts = ["\(entry.slot)번째 칸, \(DateText.short(entry.date))", "왼쪽 쪽에 그날의 식물 사진",
                         "고른 마음 \(entry.emotion.label)"]
            if let mood = entry.plantMood { parts.append(Copy.plantMoodSentence(plant.name, mood)) }
            if !entry.line.isEmpty { parts.append("\(entry.questionText) \(entry.line)") }
            return parts.joined(separator: ". ")
        }
        if let readLetter { return "이 권과 함께 맡겼던 편지. \(readLetter.fullText). 마지막 장" }
        if let sealedLetter { return "이 권과 함께 맡긴 편지는 \(DateText.short(sealedLetter.arrivesAt))에 와요. 마지막 장" }
        return "마지막 장"
    }

    // MARK: 쪽

    @ViewBuilder
    private func page(_ kind: BookPage, side: PageSide, width: CGFloat) -> some View {
        switch kind {
        case .cover:
            BookCoverPage(title: title, number: book.number, span: span, entries: entries, cloth: cloth)
        case .photo(let index):
            PageSheet(side: side) { photoPage(entries[index], width: width) }
        case .record(let index):
            PageSheet(side: side) { recordPage(entries[index]) }
        case .letter:
            PageSheet(side: side) { letterPage(width: width) }
        case .end:
            PageSheet(side: side) { endPage }
        case .blank:
            PageSheet(side: side) { Color.clear }
        }
    }

    /// 왼쪽 쪽 — 그 주의 식물 사진
    private func photoPage(_ entry: Entry, width: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("\(entry.slot)번째 칸")
                    .font(Typo.label)
                    .foregroundStyle(Palette.textTertiary)
                Spacer(minLength: 0)
                if entry.kind != .weekly {
                    Text(entry.kind == .first ? "첫날" : "편지 답장")
                        .font(Typo.label)
                        .foregroundStyle(Palette.textTertiary)
                }
            }
            Spacer(minLength: 8)
            PhotoPrint(data: entry.photoData, id: entry.persistentModelID, width: width - 44,
                       fallback: entry.emotion.group.wash, tilt: entry.slot.isMultiple(of: 2) ? 1.8 : -1.8, border: 5)
                .overlay(alignment: .top) {
                    // 사진을 붙인 종이테이프
                    Rectangle()
                        .fill(entry.emotion.group.wash.opacity(0.85))
                        .frame(width: 44, height: 14)
                        .rotationEffect(.degrees(entry.slot.isMultiple(of: 2) ? -6 : 5))
                        .offset(y: -7)
                }
            Spacer(minLength: 8)
            Text(DateText.short(entry.date))
                .font(Typo.caption)
                .foregroundStyle(Palette.textSecondary)
            pageNumber(entry.slot * 2 - 1)
        }
        .padding(14)
    }

    /// 오른쪽 쪽 — 그 주에 남긴 마음과 한 줄
    private func recordPage(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(entry.slot)번째 칸")
                .font(Typo.title)
                .tracking(Tracking.title)
                .foregroundStyle(Palette.text)
            Text(DateText.short(entry.date))
                .font(Typo.caption)
                .foregroundStyle(Palette.textSecondary)
                .padding(.top, 2)
            Rule().padding(.vertical, 12)

            SectionLabel("고른 마음")
            EmotionTag(emotion: entry.emotion)
                .padding(.top, 5)

            if !entry.care.isEmpty {
                SectionLabel("해 준 돌봄")
                    .padding(.top, 14)
                Text(entry.care.map(\.short).joined(separator: " · "))
                    .font(Typo.caption)
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }

            if let mood = entry.plantMood {
                SectionLabel("내가 본 \(plant.name)")
                    .padding(.top, 14)
                Text(mood.text)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }

            if entry.line.isEmpty {
                Text("이날은 사진과 마음만 남겼어요.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
            } else {
                SectionLabel(entry.questionText.isEmpty ? "한 줄" : entry.questionText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                Text(entry.line)
                    .font(.callout)
                    .foregroundStyle(Palette.text)
                    .lineSpacing(5)
                    .minimumScaleFactor(0.85)
                    .padding(.top, 6)
            }
            Spacer(minLength: 0)
            pageNumber(entry.slot * 2)
        }
        .padding(14)
    }

    /// 마지막 주 다음 왼쪽 쪽 — 이 권과 함께 맡긴 편지
    private func letterPage(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel("이 권과 함께 맡긴 편지")
            if let readLetter {
                Text("\(DateText.monthDay(readLetter.arrivesAt)) 도착")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.top, 2)
                Text(readLetter.fullText)
                    .font(.callout)
                    .foregroundStyle(Palette.text)
                    .lineSpacing(5)
                    .lineLimit(8)
                    .padding(.top, 12)
                Button("편지 전체 읽기") { readingLetter = readLetter }
                    .buttonStyle(QuietButtonStyle(color: Palette.brand))
                    .padding(.leading, -8)
                    .padding(.top, 4)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                Envelope()
                    .frame(width: width * 0.5, height: width * 0.34)
                    .rotationEffect(.degrees(-6))
                    .frame(maxWidth: .infinity)
                Text(sealedLetter.map { "편지는 \(DateText.short($0.arrivesAt))에 와요.\n오면 이 장에서 함께 읽어요." }
                     ?? "이 권에는 함께 맡긴 편지가 없어요.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)
                Spacer(minLength: 0)
            }
            pageNumber(entries.count * 2 + 1)
        }
        .padding(14)
    }

    /// 마지막 오른쪽 쪽 — 네 주 동안 고른 마음을 한눈에, 그리고 끝
    private var endPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(entries.count)주 동안 고른 마음")
                .font(Typo.headline)
                .foregroundStyle(Palette.text)
            Rule().padding(.vertical, 10)
            ForEach(entries) { entry in
                HStack {
                    Text("\(entry.slot)번째 칸")
                        .font(Typo.label)
                        .foregroundStyle(Palette.textTertiary)
                    Spacer(minLength: 6)
                    EmotionTag(emotion: entry.emotion)
                }
                .padding(.vertical, 5)
            }
            Spacer(minLength: 8)
            Spines(emotions: entries.map(\.emotion), spineWidth: 14, height: 50)
                .frame(maxWidth: .infinity)
            // 채우는 중인 권은 '끝' 대신, 남은 칸이 이어서 채워질 거라고만 조용히 적어요. (재촉하지 않게)
            Text(book.isOpen ? "다음 장은 이어서 채워져요" : "끝")
                .font(book.isOpen ? Typo.caption : .system(.title3, design: .serif, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            Button("표지로 돌아가기") { backToCover() }
                .buttonStyle(QuietButtonStyle(color: Palette.brand))
                .frame(maxWidth: .infinity)
        }
        .padding(14)
    }

    private func pageNumber(_ n: Int) -> some View {
        Text("\(n)")
            .font(.caption2.monospacedDigit())
            .foregroundStyle(Palette.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
    }
}

// MARK: - 넘어가는 종이 한 장

/// 책등을 축으로 넘어가는 종이 한 장. 반을 넘기 전에는 앞면, 넘은 뒤에는 뒷면이 보여요.
/// 세워질수록 빛을 비스듬히 받아 조금 어두워져요.
private struct FlippingLeaf<Front: View, Back: View>: View, Animatable {
    var progress: Double
    @ViewBuilder var front: Front
    @ViewBuilder var back: Back

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let showsBack = progress > 0.5
        ZStack {
            front
                .opacity(showsBack ? 0 : 1)
            back
                .scaleEffect(x: -1, y: 1)
                .opacity(showsBack ? 1 : 0)
        }
        .overlay {
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.3)],
                           startPoint: showsBack ? .leading : .trailing,
                           endPoint: showsBack ? .trailing : .leading)
                .opacity(sin(progress * .pi))
                .allowsHitTesting(false)
        }
        .rotation3DEffect(.degrees(-180 * progress), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.35)
    }
}

// MARK: - 쪽 모양

private enum PageSide { case left, right }

/// 책등 쪽은 곧고 바깥쪽 모서리만 둥근 종이
private struct PageShape: Shape {
    var side: PageSide

    func path(in rect: CGRect) -> Path {
        let r: CGFloat = 8
        return UnevenRoundedRectangle(topLeadingRadius: side == .left ? r : 0,
                                      bottomLeadingRadius: side == .left ? r : 0,
                                      bottomTrailingRadius: side == .right ? r : 0,
                                      topTrailingRadius: side == .right ? r : 0,
                                      style: .continuous)
            .path(in: rect)
    }
}

/// 한 쪽의 종이 — 책등 가까이에 접힌 그늘
private struct PageSheet<Content: View>: View {
    let side: PageSide
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(PageShape(side: side).fill(Palette.paper))
            .overlay(alignment: side == .left ? .trailing : .leading) {
                LinearGradient(colors: [.black.opacity(0.12), .black.opacity(0)],
                               startPoint: side == .left ? .trailing : .leading,
                               endPoint: side == .left ? .leading : .trailing)
                    .frame(width: 22)
                    .allowsHitTesting(false)
            }
            .overlay(PageShape(side: side).stroke(Palette.line, lineWidth: 1))
            .clipShape(PageShape(side: side))
    }
}

// MARK: - 표지

/// 표지 — 천 색은 이 권에서 가장 자주 고른 마음의 책 색. 사진 모음 아래 종이 라벨에 제목을 적었어요.
private struct BookCoverPage: View {
    let title: String
    let number: Int
    let span: String
    let entries: [Entry]
    let cloth: Color

    /// 라벨은 밤에도 밝은 종이라 글씨는 늘 먹색이에요.
    private let labelPaper = Color(hex: 0xFBF7EC)
    private let labelInk = Color(hex: 0x1D2621)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                // 천 — 아래 장이 비치지 않게 먼저 불투명하게 칠하고, 위에 은은한 빛만 얹어요.
                PageShape(side: .right)
                    .fill(cloth)
                    .overlay(
                        PageShape(side: .right)
                            .fill(LinearGradient(colors: [Color.white.opacity(0.14), Color.black.opacity(0.06)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    )
                // 책등 쪽 접히는 홈
                HStack(spacing: 0) {
                    Rectangle().fill(Color.black.opacity(0.2)).frame(width: 12)
                    Rectangle().fill(Color.white.opacity(0.22)).frame(width: 1.5)
                }
                // 눌러 찍은 테두리
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                    .padding(.leading, 22)
                    .padding([.trailing, .vertical], 10)

                VStack(spacing: 14) {
                    Text("\(number)권")
                        .font(.caption.weight(.bold))
                        .tracking(2)
                        .foregroundStyle(Color.white.opacity(0.92))
                    CoverCollage(entries: entries)
                        .frame(width: w * 0.62)
                    VStack(spacing: 4) {
                        Text(title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(labelInk)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(span)
                            .font(.caption2)
                            .foregroundStyle(labelInk.opacity(0.7))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: w * 0.74)
                    .background(labelPaper, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                }
                .frame(width: w - 12)
                .padding(.leading, 12)
            }
        }
    }
}

// MARK: - 넘겨 보라는 안내

/// "넘겨 보세요" — 화살표가 오른쪽에서 왼쪽으로 살짝 밀려요.
private struct TurnHint: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            Text("오른쪽 장을 넘겨 보세요")
                .font(.callout.weight(.semibold))
                .foregroundStyle(Palette.brand)
            Image(systemName: "hand.point.left.fill")
                .foregroundStyle(Palette.brand)
                .phaseAnimator(reduceMotion ? [0.0] : [0.0, -6.0]) { view, x in
                    view.offset(x: x)
                } animation: { _ in .easeInOut(duration: 0.6) }
        }
        .accessibilityHidden(true)
    }
}
