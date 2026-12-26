import SwiftUI
import SwiftData

// MARK: - 돌봄 활동 목록

/// 돌봄 활동 목록 — 홈의 '식물과 1분 쉬어 가기'에서 열어요. 보상 없이, 하고 싶을 때만.
struct CareProgramList: View {
    @State private var selected: CareActivity?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(CareActivity.allCases) { activity in
                Button { selected = activity } label: {
                    card(activity)
                }
                .buttonStyle(PressableStyle(scale: 0.97))
            }
            Text("마음이 소란할 때, 식물 곁에서 잠깐 쉬어 가요. 몇 번을 해도, 하지 않아도 괜찮아요.")
                .font(Typo.caption)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
        .fullScreenCover(item: $selected) { activity in
            CareSessionView(activity: activity)
        }
    }

    private func card(_ activity: CareActivity) -> some View {
        HStack(spacing: 14) {
            Image(systemName: activity.symbol)
                .font(.title3)
                .foregroundStyle(activity.group.ink)
                .frame(width: 48, height: 48)
                .background(activity.group.wash, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(activity.title)
                    .font(Typo.headline)
                    .foregroundStyle(Palette.text)
                Text(activity.summary)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Label(activity.durationLabel, systemImage: "clock")
                    .font(Typo.label)
                    .foregroundStyle(Palette.textTertiary)
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.textTertiary)
        }
        .padding(14)
        .chunky(RoundedRectangle(cornerRadius: 16, style: .continuous),
                face: Palette.surface, edge: Palette.line, depth: 3, stroke: Palette.line)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(activity.title), \(activity.durationLabel)")
    }
}

// MARK: - 홈의 '식물과 1분 쉬어 가기'

/// 식물이 같이 쉬어 가자고 말을 건네고, 아래에 돌봄 활동이 있어요.
struct CareBoardView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TalkingPlant(line: PlantTalk.careInvite, stage: 2, size: 104, bubble: .trailing)
                    CareProgramList()
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
            .background(PaperBackground())
            .navigationTitle(Copy.careBoardTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 돌봄 활동 화면

/// 활동 하나 — 손끝을 대고(흙·물), 동그라미를 따라 숨 쉬고(숨·기지개·소리), 잎을 쓰다듬어요.
/// 마치면 식물이 기뻐하며 한마디 해요. (보상은 없어요)
struct CareSessionView: View {
    let activity: CareActivity

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]

    // 진행
    @State private var progress: Double = 0
    @State private var touching = false
    @State private var strokes = 0
    @State private var running = false
    @State private var stepIndex = 0
    @State private var stepStart = Date.now
    @State private var doneSeconds: Double = 0
    @State private var runner: Task<Void, Never>?
    @State private var finished = false
    @State private var cue: PlantCue?
    @State private var stepTick = 0

    @State private var doneHaptic = 0

    private var weather: SkyWeather { SkyWeather(entries.first?.emotion.group) }

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.top, 8)
            Text(activity.guide)
                .font(Typo.body)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)

            Group {
                switch activity.mode {
                case .guided(let steps, let loops):
                    guidedSection(steps: steps, loops: loops)
                default:
                    VStack(spacing: 14) {
                        art
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        statusText(hintForTouch)
                        ProgressTrack(progress: progress)
                    }
                }
            }
            .padding(.top, 10)

            bottom
                .padding(.top, 18)
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .background(PaperBackground())
        .sensoryFeedback(.success, trigger: doneHaptic)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: stepTick)
        .onChange(of: touching) { _, isTouching in
            if isTouching { runHold() }
        }
        .onDisappear { runner?.cancel() }
    }

    // MARK: 위 — 닫기, 제목

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Palette.textSecondary)
                    .frame(width: 40, height: 40)
            }
            .accessibilityLabel(finished ? "닫기" : "그만하기")
            Spacer(minLength: 8)
            Text(activity.title)
                .font(Typo.headline)
                .foregroundStyle(Palette.text)
            Spacer(minLength: 8)
            // 제목이 가운데 오도록 닫기 버튼만큼 비워 둬요.
            Color.clear.frame(width: 40, height: 40)
        }
    }

    // MARK: 손끝을 대는 활동 · 쓰다듬기

    @ViewBuilder
    private var art: some View {
        switch activity {
        case .soil:
            VStack(spacing: -24) {
            if finished { finishBubble() }
            ZStack {
                InteractivePlantView(stage: 2, water: .fine, cue: cue)
                    .frame(width: 270, height: 270)
                // 흙 자리를 가리키는 동그라미 (누르고 있으면 사라져요)
                Ellipse()
                    .stroke(Palette.accent.opacity(0.7), style: StrokeStyle(lineWidth: 2.5, dash: [6, 5]))
                    .frame(width: 120, height: 30)
                    .offset(y: 270 * (121 - 100) / 200)
                    .opacity(touching || finished ? 0 : 1)
                    .phaseAnimator(reduceMotion ? [1.0] : [1.0, 1.08]) { view, s in
                        view.scaleEffect(s)
                    } animation: { _ in .easeInOut(duration: 0.8) }
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(holdGesture)
            }
        case .water:
            VStack(spacing: 4) {
            if finished { finishBubble(tailAt: 0.72) }
            HStack(alignment: .bottom, spacing: 18) {
                CupArt(level: 1 - progress * 0.85, sipping: touching)
                    .frame(width: 110, height: 150)
                PlantArtView(stage: 2, water: .fine, sway: true, expression: touching ? .drink : nil)
                    .frame(width: 140, height: 140)
            }
            .contentShape(Rectangle())
            .gesture(holdGesture)
            }
        case .leaves:
            VStack(spacing: 16) {
                if finished { finishBubble().padding(.bottom, -36) }
                InteractivePlantView(stage: 2, water: .fine, cue: cue)
                    .frame(width: 280, height: 280)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 18)
                            .onEnded { value in
                                guard !finished, abs(value.translation.width) > 44 else { return }
                                addStroke()
                            }
                    )
                if case .strokes(let n) = activity.mode {
                    HStack(spacing: 8) {
                        ForEach(0..<n, id: \.self) { i in
                            Image(systemName: i < strokes ? "leaf.fill" : "leaf")
                                .foregroundStyle(i < strokes ? Palette.leaf : Palette.textTertiary)
                                .scaleEffect(i == strokes - 1 ? 1.2 : 1)
                                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: strokes)
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
        default:
            EmptyView()
        }
    }

    private var holdGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in if !finished, !touching { touching = true } }
            .onEnded { _ in touching = false }
    }

    private var hintForTouch: String {
        if finished { return "" }
        switch activity.mode {
        case .hold(let seconds):
            let left = max(Int(ceil(seconds * (1 - progress))), 0)
            return touching ? "좋아요, 그대로… \(left)초" : (progress > 0 ? "다시 손가락을 올려 두면 이어져요" : "꾹 누르고 있어요")
        case .strokes(let n):
            return strokes == 0 ? "잎을 옆으로 쓸어 주세요" : "\(strokes) / \(n)"
        default:
            return ""
        }
    }

    /// 손가락을 대고 있는 동안만 시간이 흘러요.
    private func runHold() {
        guard case .hold(let seconds) = activity.mode, !finished else { return }
        runner?.cancel()
        runner = Task { @MainActor in
            while touching, !finished, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard touching else { break }
                progress = min(progress + 0.05 / seconds, 1)
                if progress >= 1 { complete() }
            }
        }
    }

    private func addStroke() {
        guard case .strokes(let n) = activity.mode else { return }
        strokes += 1
        cue = PlantCue(kind: .pet)
        withAnimation(.easeOut(duration: 0.25)) { progress = Double(strokes) / Double(n) }
        if strokes >= n {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.6))
                complete()
            }
        }
    }

    // MARK: 따라 하는 활동 (숨 · 기지개 · 소리)

    private func guidedSection(steps: [CareActivity.Step], loops: Int) -> some View {
        let total = steps.reduce(0) { $0 + $1.seconds } * Double(loops)
        return TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !running)) { context in
            let step = steps[stepIndex % steps.count]
            let f = running ? min(max(context.date.timeIntervalSince(stepStart) / step.seconds, 0), 1) : 0
            let overall = finished ? 1 : min((doneSeconds + f * step.seconds) / total, 1)
            VStack(spacing: 14) {
                guidedArt(step: step, fraction: f, time: context.date.timeIntervalSinceReferenceDate)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                statusText(running ? "\(step.text) · \(max(Int(ceil(step.seconds * (1 - f))), 1))" : (finished ? "" : "준비되면 시작해요"))
                ProgressTrack(progress: overall)
            }
        }
    }

    @ViewBuilder
    private func guidedArt(step: CareActivity.Step, fraction f: Double, time t: Double) -> some View {
        let ease = f * f * (3 - 2 * f)
        switch activity {
        case .breath:
            // 창밖을 보며, 아래 동그라미가 커지면 들이쉬고 작아지면 내쉬어요.
            let scale: Double = !running ? 0.7 : (step.motion == .inhale ? 0.6 + 0.4 * ease : 1 - 0.4 * ease)
            VStack(spacing: 18) {
                if finished { finishBubble().padding(.bottom, -8) }
                WeatherWindow(weather: weather) {
                    PlantArtView(stage: 2, water: .fine, sway: true, mood: .content)
                        .frame(width: WindowLayout.plantSize(210), height: WindowLayout.plantSize(210))
                }
                .frame(width: 210, height: 210 * WindowLayout.heightRatio)
                if !finished {
                    ZStack {
                        Circle().fill(Palette.secondary.opacity(0.7))
                        Circle().stroke(Palette.primary.opacity(0.6), lineWidth: 2)
                    }
                    .frame(width: 120, height: 120)
                    .scaleEffect(scale)
                }
            }
        case .stretch:
            // 식물이 위로 쭉 늘었다가 천천히 내려와요.
            let stretch: Double = !running ? 0 : (step.motion == .up ? ease : 1 - ease)
            VStack(spacing: 6) {
                if finished {
                    finishBubble().padding(.bottom, -30)
                } else {
                    Image(systemName: step.motion == .down ? "arrow.down" : "arrow.up")
                        .font(.title.weight(.bold))
                        .foregroundStyle(Palette.brand.opacity(running ? 0.8 : 0.3))
                        .offset(y: step.motion == .down ? -10 + 20 * ease : 10 - 20 * ease)
                }
                InteractivePlantView(stage: 2, water: .fine, cue: cue)
                    .frame(width: 260, height: 260)
                    .scaleEffect(x: 1 - 0.06 * stretch, y: 1 + 0.16 * stretch, anchor: .bottom)
            }
        case .listen:
            // 소리처럼 퍼지는 물결과, 귀 기울이는 식물
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let p = running ? (t * 0.35 + Double(i) / 3).truncatingRemainder(dividingBy: 1) : Double(i) / 3
                    Circle()
                        .stroke(Palette.sunInk.opacity(0.5 * (1 - p)), lineWidth: 2)
                        .frame(width: 90 + 200 * p, height: 90 + 200 * p)
                }
                VStack(spacing: 10) {
                    if finished { finishBubble().padding(.bottom, -30) }
                    PlantArtView(stage: 2, water: .fine, sway: true, expression: running ? .hum : nil)
                        .frame(width: 170, height: 170)
                    Text(running ? step.text : " ")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Palette.text)
                        .contentTransition(.opacity)
                }
            }
        default:
            EmptyView()
        }
    }

    private func startGuided() {
        guard case .guided(let steps, let loops) = activity.mode, !running, !finished else { return }
        running = true
        runner?.cancel()
        runner = Task { @MainActor in
            doneSeconds = 0
            var index = 0
            for _ in 0..<loops {
                for step in steps {
                    guard !Task.isCancelled else { return }
                    stepIndex = index
                    stepStart = .now
                    stepTick += 1
                    if step.motion == .up { cue = PlantCue(kind: .cheer) }
                    if step.motion == .down { cue = PlantCue(kind: .nod) }
                    try? await Task.sleep(for: .seconds(step.seconds))
                    doneSeconds += step.seconds
                    index += 1
                }
            }
            guard !Task.isCancelled else { return }
            running = false
            complete()
        }
    }

    // MARK: 아래

    @ViewBuilder
    private var bottom: some View {
        if finished {
            VStack(spacing: 12) {
                Text("함께 쉬어 줘서 고마워요.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                Button("닫기") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                Button("한 번 더 하기") { restart() }
                    .buttonStyle(QuietButtonStyle())
            }
            .transition(.scale(scale: 0.9, anchor: .bottom).combined(with: .opacity))
        } else if case .guided = activity.mode {
            Button(running ? "따라 하는 중…" : "시작하기") { startGuided() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(running)
        } else {
            // 손끝·쓰다듬기 활동은 화면을 직접 만지면 시작돼요.
            Color.clear.frame(height: 54)
        }
    }

    /// 마친 뒤 식물 머리 위에 뜨는 말풍선 (꼬리가 식물을 가리켜요)
    private func finishBubble(tailAt: CGFloat = 0.5) -> some View {
        Text(activity.afterword)
            .font(.callout.weight(.medium))
            .foregroundStyle(Palette.text)
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 10 + 8)
            .background {
                BubbleShape(tail: .bottom, tailAt: tailAt, tailSize: 8).fill(Palette.surface)
                BubbleShape(tail: .bottom, tailAt: tailAt, tailSize: 8).stroke(Palette.line, lineWidth: 1.5)
            }
            .fixedSize()
            .zIndex(1)
            .transition(.scale(scale: 0.5, anchor: UnitPoint(x: tailAt, y: 1)).combined(with: .opacity))
    }

    private func statusText(_ text: String) -> some View {
        Text(text.isEmpty ? " " : text)
            .font(Typo.headline)
            .foregroundStyle(Palette.text)
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(.snappy, value: text)
    }

    // MARK: 마침

    private func complete() {
        guard !finished else { return }
        touching = false
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
            finished = true
            progress = 1
        }
        cue = PlantCue(kind: .cheer)
        doneHaptic += 1
    }

    private func restart() {
        runner?.cancel()
        withAnimation(.easeInOut(duration: 0.25)) {
            finished = false
            progress = 0
            strokes = 0
            running = false
            stepIndex = 0
            doneSeconds = 0
        }
    }
}

// MARK: - 작은 부품

/// 활동이 얼마나 지났는지 보여 주는 두툼한 막대
private struct ProgressTrack: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.surfaceSunken)
                Capsule().fill(Palette.primary)
                    .frame(width: max(geo.size.width * progress, progress > 0 ? 14 : 0))
                    .overlay(alignment: .top) {
                        Capsule().fill(Color.white.opacity(0.25)).frame(height: 4).padding(.horizontal, 6).padding(.top, 3)
                    }
            }
        }
        .frame(height: 14)
        .animation(.easeOut(duration: 0.2), value: progress)
        .accessibilityElement()
        .accessibilityLabel("진행")
        .accessibilityValue("\(Int(progress * 100))퍼센트")
    }
}

/// 물컵 — 마실수록 물이 줄고, 누르고 있으면 살짝 기울어져요.
private struct CupArt: View {
    let level: Double
    let sipping: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let cup = Path { p in
                p.move(to: CGPoint(x: w * 0.1, y: h * 0.08))
                p.addLine(to: CGPoint(x: w * 0.9, y: h * 0.08))
                p.addLine(to: CGPoint(x: w * 0.78, y: h * 0.98))
                p.addLine(to: CGPoint(x: w * 0.22, y: h * 0.98))
                p.closeSubpath()
            }
            ZStack {
                cup.fill(Color.white.opacity(0.55))
                Rectangle()
                    .fill(LinearGradient(colors: [Color(hex: 0xA9D6EE), Color(hex: 0x7DBCE0)], startPoint: .top, endPoint: .bottom))
                    .frame(height: h * 0.9 * level)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, h * 0.02)
                    .mask(cup)
                    .animation(.easeOut(duration: 0.2), value: level)
                cup.stroke(Color(hex: 0x8FB3C6), lineWidth: 2.5)
            }
        }
        .rotationEffect(.degrees(sipping ? -8 : 0), anchor: .bottom)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: sipping)
        .accessibilityLabel("물컵")
    }
}
