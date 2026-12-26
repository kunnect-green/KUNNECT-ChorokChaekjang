import SwiftUI

/// 단계 표시 — 막대 대신 작은 흙길이에요.
/// 작은 식물이 지금 단계의 자리에 서 있다가, 한 단계를 마치면 그 자리에 씨를 떨어뜨리고(→ 새싹),
/// 다음 자리로 폴짝 뛰어 건너가요. 뒤로 가면 거꾸로 폴짝 돌아오고, 돌아온 자리의 새싹은 다시 빈 자리가 돼요.
///
/// 흐름(시작하기·들여다보기) 전체에 하나만 두어, 화면이 옆으로 넘어가도 이 길은 제자리에서 이어서 움직여요.
/// '동작 줄이기'에서는 뛰지 않고 자리만 바뀌어요.
struct StepTrail: View {
    /// 지금 단계 (1부터)
    let step: Int
    let total: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// 새싹이 돋은 자리와 돋기 시작한 때
    @State private var sprouts: [Int: Date] = [:]
    /// 지금 진행 중인 이동 (없으면 제자리)
    @State private var hop: Hop?
    /// 식물이 서 있는(또는 도착할) 자리
    @State private var spot: Int
    @State private var landed = 0

    private struct Hop {
        var from: Int
        var to: Int
        var start: Date
        /// 앞으로 갈 때는 씨를 뿌리는 시간만큼 기다렸다 뛰어요.
        var forward: Bool
        var delay: Double { forward ? 0.32 : 0 }
        var duration: Double { 0.5 }
        var end: Date { start.addingTimeInterval(delay + duration) }
    }

    init(step: Int, total: Int) {
        self.step = step
        self.total = total
        _spot = State(initialValue: step)
        let past = Date.distantPast
        _sprouts = State(initialValue: Dictionary(uniqueKeysWithValues: (1..<max(step, 1)).map { ($0, past) }))
    }

    private let groundY: CGFloat = 38
    private let plantSize: CGFloat = 40

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animating)) { context in
                let now = context.date
                ZStack(alignment: .topLeading) {
                    ground(width: w)
                    ForEach(1...max(total, 1), id: \.self) { i in
                        plot(i, now: now)
                            .position(x: x(of: i, width: w), y: groundY)
                    }
                    seed(width: w, now: now)
                    character(width: w, now: now)
                }
            }
        }
        .frame(height: 44)
        .allowsHitTesting(false)
        .onChange(of: step) { old, new in move(from: old, to: new) }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: landed)
        .accessibilityElement()
        .accessibilityLabel("\(total)단계 중 \(step)단계")
    }

    /// 움직이는 동안만 매 프레임 그려요.
    private var animating: Bool {
        guard !reduceMotion, scenePhase == .active else { return false }
        if let hop, hop.end > .now { return true }
        return sprouts.values.contains { Date.now.timeIntervalSince($0) < 0.7 }
    }

    private func x(of i: Int, width: CGFloat) -> CGFloat {
        let inset: CGFloat = 18
        guard total > 1 else { return width / 2 }
        return inset + (width - inset * 2) * CGFloat(i - 1) / CGFloat(total - 1)
    }

    // MARK: 이동

    private func move(from old: Int, to new: Int) {
        guard old != new else { return }
        let now = Date.now
        if new > old {
            // 지나온 자리마다 씨를 뿌려요 (보통은 한 칸)
            for i in old..<new where sprouts[i] == nil { sprouts[i] = reduceMotion ? .distantPast : now.addingTimeInterval(0.12) }
        } else {
            for i in new..<old { sprouts[i] = nil }
        }
        spot = new
        if reduceMotion {
            hop = nil
            return
        }
        let next = Hop(from: old, to: new, start: now, forward: new > old)
        hop = next
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(next.delay + next.duration))
            guard hop?.start == next.start else { return }
            landed += 1
            // 착지 뒤 잠깐 있다가 이동을 끝내요. (매 프레임 그리기도 여기서 멈춰요)
            try? await Task.sleep(for: .seconds(0.25))
            guard hop?.start == next.start else { return }
            hop = nil
        }
    }

    // MARK: 그리기

    /// 흙길 — 지나온 곳은 진하게, 앞으로 갈 곳은 점선으로
    private func ground(width w: CGFloat) -> some View {
        let first = x(of: 1, width: w), last = x(of: total, width: w), here = x(of: spot, width: w)
        return ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: first, y: groundY))
                p.addLine(to: CGPoint(x: last, y: groundY))
            }
            .stroke(Palette.line, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.1, 7]))
            Capsule()
                .fill(Palette.sand.opacity(0.75))
                .frame(width: max(here - first, 0), height: 3)
                .offset(x: first, y: groundY - 1.5)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.5).delay(0.3), value: spot)
        }
    }

    /// 자리 하나 — 흙 둔덕, 지나온 자리에는 새싹
    private func plot(_ i: Int, now: Date) -> some View {
        let sproutAge = sprouts[i].map { now.timeIntervalSince($0) }
        let grow: Double = {
            guard let age = sproutAge else { return 0 }
            if reduceMotion || age > 0.7 { return 1 }
            return age < 0.18 ? 0 : springOut((age - 0.18) / 0.5)
        }()
        return ZStack {
            Ellipse()
                .fill(sproutAge != nil ? Palette.soilInk : Palette.line)
                .frame(width: 13, height: 5)
            SproutShape()
                .fill(Palette.leaf)
                .frame(width: 14, height: 13)
                .scaleEffect(grow, anchor: .bottom)
                .offset(y: -8)
                .opacity(grow > 0 ? 1 : 0)
        }
    }

    /// 앞으로 갈 때 떠나는 자리에 떨어지는 씨
    @ViewBuilder
    private func seed(width w: CGFloat, now: Date) -> some View {
        if let hop, hop.forward {
            let t = now.timeIntervalSince(hop.start)
            if t >= 0, t < 0.32 {
                let q = t / 0.3
                Ellipse()
                    .fill(Palette.potShade)
                    .frame(width: 4, height: 5)
                    .position(x: x(of: hop.from, width: w) + 4, y: groundY - 20 + 18 * CGFloat(q * q))
            }
        }
    }

    /// 작은 식물 — 제자리에서는 숨 쉬고, 이동할 때는 움츠렸다 포물선으로 뛰어 착지해요.
    private func character(width w: CGFloat, now: Date) -> some View {
        var cx = x(of: spot, width: w)
        var lift: CGFloat = 0
        var squash: CGFloat = 0
        var turn: Double = 0
        if let hop, !reduceMotion {
            let t = now.timeIntervalSince(hop.start) - hop.delay
            let fromX = x(of: hop.from, width: w), toX = x(of: hop.to, width: w)
            let dir: Double = hop.to > hop.from ? 1 : -1
            if t < 0 {
                // 씨를 뿌리는 동안 제자리에서 살짝 움츠려요 (예비 동작)
                cx = fromX
                squash = 0.12 * CGFloat(min(1, (t + hop.delay) / hop.delay))
            } else if t < hop.duration {
                let q = t / hop.duration
                let eased = q < 0.5 ? 2 * q * q : 1 - pow(-2 * q + 2, 2) / 2
                cx = fromX + (toX - fromX) * CGFloat(eased)
                lift = 16 * CGFloat(sin(.pi * q))
                squash = q < 0.15 ? -0.12 : (q > 0.85 ? 0.1 * CGFloat((q - 0.85) / 0.15) : -0.06)
                turn = 8 * dir * sin(.pi * q)
            } else if t < hop.duration + 0.18 {
                // 착지 — 찌그러졌다 돌아와요
                let q = (t - hop.duration) / 0.18
                cx = toX
                squash = 0.1 * CGFloat(1 - q)
            }
        }
        // 그림 틀 아래의 빈 곳만큼 내려, 화분이 흙길에 닿게 해요.
        let footY = groundY + plantSize * (200 - 184) / 200 - plantSize / 2
        return PlantArtView(stage: 1, water: .fine, sway: true)
            .frame(width: plantSize, height: plantSize)
            .scaleEffect(x: 1 + squash, y: 1 - squash, anchor: .bottom)
            .rotationEffect(.degrees(turn), anchor: .bottom)
            .position(x: cx, y: footY - lift)
    }

    /// 끝에서 아주 살짝 넘쳤다 돌아오는 곡선 (새싹이 톡 돋을 때)
    private func springOut(_ x: Double) -> Double {
        let q = min(max(x, 0), 1)
        return 1 + 2.2 * pow(q - 1, 3) + 1.2 * pow(q - 1, 2)
    }
}

/// 떡잎 두 장과 줄기
struct SproutShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        let base = CGPoint(x: rect.midX, y: rect.maxY)
        let top = CGPoint(x: rect.midX, y: rect.minY + h * 0.45)
        // 줄기
        p.addRoundedRect(in: CGRect(x: rect.midX - w * 0.06, y: top.y, width: w * 0.12, height: base.y - top.y),
                         cornerSize: CGSize(width: w * 0.06, height: w * 0.06))
        // 왼쪽 잎
        p.move(to: top)
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY + h * 0.12), control: CGPoint(x: rect.minX + w * 0.1, y: top.y + h * 0.1))
        p.addQuadCurve(to: top, control: CGPoint(x: rect.midX - w * 0.05, y: rect.minY))
        // 오른쪽 잎
        p.move(to: top)
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.maxX - w * 0.1, y: top.y + h * 0.1))
        p.addQuadCurve(to: top, control: CGPoint(x: rect.midX + w * 0.05, y: rect.minY - h * 0.1))
        return p
    }
}

extension View {
    /// 흐름의 맨 위(뒤로·닫기 버튼 사이)에 흙길 단계 표시를 하나 얹어요. step이 nil이면 감춰요.
    func stepTrail(_ step: Int?, total: Int) -> some View {
        overlay(alignment: .top) {
            if let step {
                StepTrail(step: step, total: total)
                    .padding(.horizontal, 62)
                    .transition(.opacity)
            }
        }
    }
}
