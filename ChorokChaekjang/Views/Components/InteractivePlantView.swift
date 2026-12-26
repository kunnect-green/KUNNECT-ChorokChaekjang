import SwiftUI

/// 화면이 식물에게 "지금 이렇게 반응해 줘"라고 보내는 신호
/// (같은 반응을 연달아 보내도 매번 새로 시작하도록 id를 새로 만들어요)
struct PlantCue: Equatable {
    var kind: PlantArtView.Reaction.Kind
    var id = UUID()
}

/// 누를 때마다 꺼내는 반응 덱 — 여섯 가지를 섞어 하나씩 꺼내고, 다 쓰면 다시 섞어요.
/// 새로 섞을 때 방금 나온 반응이 맨 앞에 오지 않게 해서, 같은 반응이 연달아 나오지 않아요.
struct TapDeck {
    static let kinds: [PlantArtView.Reaction.Kind] = [.giggle, .surprise, .wink, .shy, .hum, .pet]
    private var queue: [PlantArtView.Reaction.Kind] = []
    private var last: PlantArtView.Reaction.Kind?

    mutating func next() -> PlantArtView.Reaction.Kind {
        if queue.isEmpty {
            var fresh = Self.kinds.shuffled()
            if fresh.first == last, fresh.count > 1 { fresh.swapAt(0, fresh.count - 1) }
            queue = fresh
        }
        let kind = queue.removeFirst()
        last = kind
        return kind
    }
}

/// 만질 수 있는 식물 — 듀오링고 캐릭터처럼 누르면 매번 다른 표정으로 반응해요.
/// - 손이 닿는 순간 화분이 살짝 눌려요 (손을 뗄 때가 아니라 닿을 때 반응).
/// - 손가락이 닿아 있는 동안 눈이 손가락 쪽을 따라 바라봐요.
/// - 톡: 덱에서 다음 반응(키득·깜짝·윙크·쑥스·흥얼·살랑). 같은 반응이 연달아 나오지 않아요.
/// - 연타: 1.6초 안에 4번 넘게 → 간질간질, 3초 안에 7번 → 어질어질. 화내거나 토라지지는 않아요.
/// - 꾹(0.45초): 눈을 감고 발그레, 하트가 떠올라요. 손을 떼면 천천히 돌아와요.
/// - 옆으로 끌면 손가락을 1:1로 따라 기울고, 멀리 끌수록 고무줄처럼 버텨요 (최대 약 15°).
/// - 놓으면 손가락 속도를 이어받아 제자리로 돌아와요. 돌아오는 중에 다시 잡아도 그 자리에서 이어져요.
/// - 위아래로 끌면 아무것도 하지 않아요. 화면 스크롤을 방해하지 않게요.
/// - '동작 줄이기'가 켜져 있으면 움직임 없이 표정과 진동만 남겨요.
struct InteractivePlantView: View {
    var stage: Int
    var water: WaterState
    /// 화면에서 보내는 반응 (한 장을 남겼을 때 등)
    var cue: PlantCue? = nil
    /// 생각하는 중 (한 줄을 읽고 답장을 쓰는 동안)
    var thinking: Bool = false
    /// 머무는 표정 (고른 마음을 따라 비출 때)
    var mood: PlantArtView.Mood? = nil
    /// 말하는 중 (입 모양)
    var speech: PlantSpeech? = nil
    /// 누르기 반응이 정해질 때 — 말풍선을 바꾸는 데 써요
    var onReact: ((PlantArtView.Reaction.Kind) -> Void)? = nil
    /// 꾹 누르기가 시작되거나 끝날 때
    var onHold: ((Bool) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tilt: Double = 0          // 도
    @State private var squish: CGFloat = 1       // 1 = 원래 모양
    @State private var isPressing = false
    @State private var axis: Axis?               // 끄는 방향이 정해지기 전에는 nil
    @State private var pokes = 0
    @State private var size: CGSize = .zero
    /// 손가락 쪽을 바라보는 방향 (-1...1). 손을 떼면 nil.
    @State private var gaze: CGPoint?
    @State private var reaction: PlantArtView.Reaction?
    /// '동작 줄이기'일 때 움직임 대신 잠깐 보여 주는 표정
    @State private var stillExpression: PlantArtView.Reaction.Kind?
    @State private var stillToken = UUID()
    @State private var deck = TapDeck()
    /// 최근에 누른 때 (연타를 세요)
    @State private var tapTimes: [Date] = []
    @State private var held = false
    @State private var holdTask: Task<Void, Never>?
    /// 손이 닿아 있는 동안 true. 스크롤이 터치를 가져가 제스처가 취소돼도 자동으로 false가 돼요.
    @GestureState private var touching = false

    /// 이만큼 움직이기 전에는 방향을 정하지 않아요 (잘못된 방향으로 튀는 것 방지)
    private let directionThreshold: CGFloat = 10
    /// 고무줄이 버티는 거리(pt). 화면에서는 이보다 멀리 가지 않아요.
    private let reach: CGFloat = 50
    /// 끈 거리 1pt당 기울기(도)
    private let degreesPerPoint = 0.3
    /// 꾹 누르기로 보는 시간(초)
    private let holdDelay: Double = 0.45

    var body: some View {
        PlantArtView(stage: stage, water: water, sway: true,
                     gaze: gaze, reaction: reaction, thinking: thinking,
                     expression: stillExpression, mood: mood, held: held, speech: speech)
            // 눌리면 아래를 기준으로 낮고 넓게 — 실제로 말랑한 것을 누른 것처럼
            .scaleEffect(x: 1 + (1 - squish) * 0.5, y: squish, anchor: .bottom)
            .rotationEffect(.degrees(tilt), anchor: UnitPoint(x: 0.5, y: 0.92))
            // 그림 틀 위쪽의 빈 곳(잎이 닿지 않는 곳)은 누를 수 있는 곳에서 빼요.
            .contentShape(TopTrimmedRect(fraction: PlantArtView.emptyTopFraction(stage: stage)))
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .simultaneousGesture(dragGesture)
            // 제스처가 끝나지 못하고 취소됐을 때(예: 스크롤이 가져감)도 화분이 눌린 채 남지 않게요.
            .onChange(of: touching) { _, isTouching in
                guard !isTouching, isPressing else { return }
                axis = nil
                isPressing = false
                gaze = nil
                endHold()
                release(velocity: 0)
            }
            .onChange(of: cue) { _, new in
                guard let new else { return }
                react(new.kind)
            }
            .onDisappear { holdTask?.cancel() }
            .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: pokes)
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: held) { _, new in new }
            .accessibilityAction(named: "인사하기") { poke() }
            .accessibilityAction(named: "쓰다듬기") { pet() }
            .accessibilityAction(named: "간지럽히기") { tickle() }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                if !isPressing {
                    isPressing = true
                    if !reduceMotion { withAnimation(Motion.press) { squish = 0.95 } }
                    startHoldTimer()
                }
                lookAt(value.location)

                let dx = value.translation.width, dy = value.translation.height
                if axis == nil, !held, hypot(dx, dy) > directionThreshold {
                    holdTask?.cancel()
                    axis = abs(dx) > abs(dy) ? .horizontal : .vertical
                    if axis == .vertical {   // 스크롤에게 양보
                        gaze = nil
                        release(velocity: 0)
                    }
                }

                guard axis == .horizontal, !held, !reduceMotion else { return }
                let target = Double(rubberband(dx, dimension: reach)) * degreesPerPoint
                withAnimation(Motion.track) { tilt = target }
            }
            .onEnded { value in
                defer { axis = nil; isPressing = false; gaze = nil }
                holdTask?.cancel()
                if held {
                    endHold()
                    release(velocity: 0)
                    return
                }
                switch axis {
                case nil:
                    poke()
                case .horizontal:
                    // 손가락 속도(pt/s) → 기울기 속도(도/s) → 남은 거리 대비 속도
                    let slope = Double(rubberbandSlope(value.translation.width, dimension: reach))
                    let angularVelocity = Double(value.velocity.width) * slope * degreesPerPoint
                    release(velocity: angularVelocity)
                case .vertical:
                    break   // 이미 놓아 두었어요
                }
            }
    }

    /// 손가락 위치를 바라보는 방향(-1...1)으로 바꿔요. 얼굴은 그림 아래쪽에 있어서 기준점을 조금 내려 잡아요.
    private func lookAt(_ point: CGPoint) {
        guard axis != .vertical, size.width > 0, size.height > 0, !reduceMotion else { return }
        let x = (point.x - size.width / 2) / (size.width / 2)
        let y = (point.y - size.height * 0.7) / (size.height / 2)
        gaze = CGPoint(x: min(max(x, -1), 1), y: min(max(y, -1), 1))
    }

    /// 손을 놓았을 때: 속도를 이어받아 제자리로
    private func release(velocity angularVelocity: Double) {
        guard !reduceMotion else { tilt = 0; squish = 1; return }
        let remaining = 0 - tilt
        let relative = abs(remaining) > 0.5 ? min(max(angularVelocity / remaining, -30), 30) : 0
        withAnimation(Motion.momentum(relativeVelocity: relative)) { tilt = 0 }
        withAnimation(Motion.standard) { squish = 1 }
    }

    // MARK: 꾹 누르기

    private func startHoldTimer() {
        holdTask?.cancel()
        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(holdDelay))
            guard !Task.isCancelled, isPressing, axis == nil else { return }
            held = true
            onHold?(true)
            // 꾹 누르는 동안은 눌린 모양을 조금 풀어, 기대어 쉬는 느낌을 줘요.
            if !reduceMotion { withAnimation(Motion.standard) { squish = 0.97 } }
        }
    }

    private func endHold() {
        holdTask?.cancel()
        guard held else { return }
        held = false
        onHold?(false)
    }

    // MARK: 톡

    /// 톡 건드렸을 때: 말랑하게 눌렸다가 돌아오고, 덱에서 다음 반응을 꺼내요. 연타면 간질간질 → 어질어질.
    private func poke() {
        pokes += 1
        let now = Date()
        // 어질어질한 동안 더 누르면 몸만 말랑하게 눌리고 표정은 이어 가요.
        if let reaction, reaction.kind == .dizzy, now.timeIntervalSince(reaction.start) < 1.6 {
            bounceBack()
            return
        }
        tapTimes = tapTimes.filter { now.timeIntervalSince($0) < 3 } + [now]
        let quick = tapTimes.filter { now.timeIntervalSince($0) < 1.6 }.count
        let kind: PlantArtView.Reaction.Kind
        if tapTimes.count >= 7 {
            kind = .dizzy
            tapTimes.removeAll()
        } else if quick >= 4 {
            kind = .tickle
        } else {
            kind = deck.next()
        }
        bounceBack()
        react(kind)
        onReact?(kind)
    }

    private func pet() {
        pokes += 1
        bounceBack()
        react(.pet)
        onReact?(.pet)
    }

    private func tickle() {
        pokes += 1
        bounceBack()
        react(.tickle)
        onReact?(.tickle)
    }

    /// 눌린 몸이 천천히 부풀어 돌아와요. (통통 튀는 대신 넘침을 아주 조금만)
    private func bounceBack() {
        guard !reduceMotion else { squish = 1; return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) { squish = 1 }
    }

    /// 반응을 보여 줘요. '동작 줄이기'가 켜져 있으면 몸은 움직이지 않고,
    /// 표정만 짧게 크로스페이드로 바뀌었다가 돌아와요. (움직임은 빼도 피드백은 남겨요)
    private func react(_ kind: PlantArtView.Reaction.Kind) {
        guard reduceMotion else {
            reaction = .init(kind: kind)
            return
        }
        let token = UUID()
        stillToken = token
        withAnimation(.easeInOut(duration: 0.25)) { stillExpression = kind }
        let hold = PlantArtView.Reaction(kind: kind).duration * 0.75
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(hold))
            // 그 사이 새 반응이 시작됐다면 그쪽에 맡겨요.
            guard stillToken == token else { return }
            withAnimation(.easeInOut(duration: 0.35)) { stillExpression = nil }
        }
    }
}

/// 위쪽 일부를 잘라 낸 사각형 (fraction: 잘라 낼 높이 비율)
private struct TopTrimmedRect: Shape {
    var fraction: CGFloat
    func path(in rect: CGRect) -> Path {
        let cut = rect.height * min(max(fraction, 0), 1)
        return Path(CGRect(x: rect.minX, y: rect.minY + cut, width: rect.width, height: rect.height - cut))
    }
}

#Preview {
    InteractivePlantView(stage: 3, water: .fine)
        .frame(height: 240)
        .padding()
        .background(Palette.background)
}
