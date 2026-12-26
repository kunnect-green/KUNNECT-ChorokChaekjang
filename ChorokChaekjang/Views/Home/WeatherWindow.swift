import SwiftUI

/// 창밖 날씨 — 가장 최근에 고른 마음의 책(색 그룹)을 따라 바뀌어요.
/// 햇빛 → 맑음 · 잎 → 바람 · 흙 → 흐림 · 비 → 비. 좋은 날씨·나쁜 날씨로 말하지 않고, 고른 마음을 하늘로 비춰 줄 뿐이에요.
enum SkyWeather: Equatable {
    case sunny, breezy, cloudy, rainy

    init(_ group: EmotionGroup?) {
        switch group {
        case .sun, nil: self = .sunny
        case .leaf: self = .breezy
        case .soil: self = .cloudy
        case .rain: self = .rainy
        }
    }

    var label: String {
        switch self {
        case .sunny: "맑음"
        case .breezy: "산들바람"
        case .cloudy: "흐림"
        case .rainy: "비"
        }
    }

    fileprivate var sky: [Color] {
        switch self {
        case .sunny: [Color(hex: 0x86C2F0), Color(hex: 0xCDE7FA)]
        case .breezy: [Color(hex: 0x95CAF0), Color(hex: 0xDAEEFB)]
        case .cloudy: [Color(hex: 0x9CA7B6), Color(hex: 0xD2D8DF)]
        case .rainy: [Color(hex: 0x7A8697), Color(hex: 0xAAB3BF)]
        }
    }

    /// 커튼이 바람에 흔들리는 세기(도)
    fileprivate var curtainSway: Double {
        switch self {
        case .breezy: 5
        case .rainy: 2
        default: 1.4
        }
    }
}

/// 창 안 식물의 크기와 자리. 창을 그릴 때와 말풍선 꼬리를 식물에 맞출 때 같은 값을 써요.
/// (식물 그림 틀은 200×200 — 화분 바닥 186, 맨 바깥 잎 끝은 왼쪽 46·높이 105쯤)
enum WindowLayout {
    static let frameWidth: CGFloat = 7
    static let sillHeight: CGFloat = 22
    /// 창 높이 = 너비 × heightRatio
    static let heightRatio: CGFloat = 1.12
    /// 식물 그림 틀 = 창 너비 × plantScale
    static let plantScale: CGFloat = 0.86

    static func plantSize(_ width: CGFloat) -> CGFloat { width * plantScale }
    /// 그림 틀 아래 빈 곳만큼 내려서 화분 바닥을 창턱 위에 앉혀요.
    static func plantDrop(_ width: CGFloat) -> CGFloat { -sillHeight + plantSize(width) * 14 / 200 + 4 }
    /// 식물 그림 틀의 윗변 (창 위에서부터)
    static func plantTop(_ width: CGFloat) -> CGFloat {
        width * heightRatio + plantDrop(width) - plantSize(width)
    }
    /// 말풍선 꼬리가 닿는 높이 — 옆으로 뻗은 잎 끝
    static func talkY(_ width: CGFloat) -> CGFloat { plantTop(width) + plantSize(width) * 108 / 200 }
    /// 창 왼쪽에서 잎 끝까지 — 말풍선이 이만큼 창 안으로 들어와요.
    static func talkInset(_ width: CGFloat) -> CGFloat { width / 2 - plantSize(width) * 0.25 }
}

/// 커튼 달린 창문 — 하늘이 움직이고, 식물은 창턱에 앉아 있어요.
/// 화면에 보이는 동안만 움직이고, '동작 줄이기'에서는 멈춘 하늘을 보여 줘요.
struct WeatherWindow<Plant: View>: View {
    let weather: SkyWeather
    @ViewBuilder var plant: Plant

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.decor) private var decor
    @State private var isOnScreen = false

    private var running: Bool { !reduceMotion && isOnScreen && scenePhase == .active }

    /// 창틀 두께, 창턱 높이
    private let frameWidth = WindowLayout.frameWidth
    private let sillHeight = WindowLayout.sillHeight

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let glass = CGRect(x: frameWidth, y: frameWidth, width: w - frameWidth * 2, height: h - frameWidth - sillHeight)
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !running)) { context in
                let t = running ? context.date.timeIntervalSinceReferenceDate : 0
                ZStack(alignment: .topLeading) {
                    // 창틀
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Palette.print)
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.line, lineWidth: 1.5))

                    // 하늘과 바깥 풍경
                    Canvas { ctx, size in drawSky(ctx, size: size, t: t) }
                        .frame(width: glass.width, height: glass.height)
                        .overlay(colorScheme == .dark ? Color.black.opacity(0.22) : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .offset(x: glass.minX, y: glass.minY)

                    // 가운데 창살
                    Rectangle()
                        .fill(Palette.print)
                        .frame(width: 4, height: glass.height)
                        .offset(x: w / 2 - 2, y: glass.minY)
                        .opacity(0.9)

                    // 커튼 — 위를 붙잡고 아래가 흔들려요.
                    curtain(t: t, left: true)
                        .frame(width: w * 0.24, height: h - sillHeight + 4)
                        .offset(x: 2, y: 2)
                    curtain(t: t, left: false)
                        .frame(width: w * 0.24, height: h - sillHeight + 4)
                        .offset(x: w - w * 0.24 - 2, y: 2)

                    // 줄 전구 (씨앗으로 들인 꾸밈) — 창 위쪽에 늘어져 하나씩 반짝여요.
                    if decor.contains(.fairyLights) {
                        FairyLights(t: t)
                            .frame(width: glass.width - 6, height: 26)
                            .offset(x: glass.minX + 3, y: glass.minY + 2)
                            .transition(.opacity)
                    }

                    // 창턱
                    VStack(spacing: 0) {
                        Rectangle().fill(Palette.sand).frame(height: 5)
                        Rectangle().fill(Palette.sand.opacity(0.75))
                        Rectangle().fill(Palette.sandShade).frame(height: 3)
                    }
                    .frame(width: w + 8, height: sillHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .offset(x: -4, y: h - sillHeight)

                    // 물뿌리개 (씨앗으로 들인 꾸밈) — 창턱 오른쪽에
                    if decor.contains(.wateringCan) {
                        WateringCanArt()
                            .frame(width: 30, height: 22)
                            .position(x: w * 0.86, y: h - sillHeight - 10)
                            .transition(.scale(scale: 0.4, anchor: .bottom).combined(with: .opacity))
                    }

                    // 식물 오른쪽 위의 작은 날씨 표시 (참고 그림의 반짝·바람·한숨·하트)
                    mark(t: t)
                        .position(x: w / 2 + WindowLayout.plantSize(w) * 0.36,
                                  y: WindowLayout.plantTop(w) + WindowLayout.plantSize(w) * 0.27)
                }
            }
            // 식물은 매 프레임 다시 그리는 하늘 밖에 두어요. (식물은 스스로 숨 쉬고 반응해요)
            .overlay(alignment: .bottom) {
                // 화분 바닥이 창턱 위에 닿게 (그림 틀 아래 빈 곳만큼 내려요)
                plant
                    .offset(y: WindowLayout.plantDrop(w))
            }
        }
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
    }

    // MARK: 하늘

    private func drawSky(_ ctx: GraphicsContext, size: CGSize, t: Double) {
        let w = size.width, h = size.height
        let rect = CGRect(origin: .zero, size: size)
        ctx.fill(Path(rect), with: .linearGradient(Gradient(colors: weather.sky),
                                                  startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))

        switch weather {
        case .sunny:
            // 해 — 은은한 빛무리와 천천히 도는 햇살
            let sun = CGPoint(x: w * 0.28, y: h * 0.24)
            let r = w * 0.11
            ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r * 2, y: sun.y - r * 2, width: r * 4, height: r * 4)),
                     with: .color(Color(hex: 0xFFF6C4).opacity(0.35 + 0.1 * sin(t * 1.3))))
            var rays = Path()
            for i in 0..<10 {
                let a = Double(i) / 10 * 2 * .pi + t * 0.25
                rays.move(to: CGPoint(x: sun.x + cos(a) * r * 1.45, y: sun.y + sin(a) * r * 1.45))
                rays.addLine(to: CGPoint(x: sun.x + cos(a) * r * 1.95, y: sun.y + sin(a) * r * 1.95))
            }
            ctx.stroke(rays, with: .color(Color(hex: 0xF7D25A)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: r * 2, height: r * 2)),
                     with: .color(Color(hex: 0xFFE27A)))
            drawCloud(ctx, at: CGPoint(x: wrap(t * 5, w + 60) - 30 + w * 0.3, y: h * 0.4), scale: w * 0.0085, alpha: 0.95)

        case .breezy:
            // 바람결과 날리는 잎
            for i in 0..<3 {
                let x = wrap(t * 34 + Double(i) * 70, w + 120) - 60
                let y = h * (0.2 + 0.16 * Double(i))
                var streak = Path()
                streak.move(to: CGPoint(x: x, y: y))
                streak.addQuadCurve(to: CGPoint(x: x + 46, y: y - 4), control: CGPoint(x: x + 22, y: y + 5))
                ctx.stroke(streak, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
            for i in 0..<5 {
                let x = wrap(t * 40 + Double(i) * 47, w + 40) - 20
                let y = h * (0.18 + 0.13 * Double(i)) + sin(t * 2 + Double(i)) * 6
                var leafCtx = ctx
                leafCtx.translateBy(x: x, y: y)
                leafCtx.rotate(by: .radians(t * 3 + Double(i)))
                leafCtx.fill(LeafShape().path(in: CGRect(x: -3, y: -7, width: 6, height: 14)),
                             with: .color(i.isMultiple(of: 2) ? Palette.leaf : Palette.leafLight))
            }
            drawCloud(ctx, at: CGPoint(x: wrap(t * 9, w + 60) - 30, y: h * 0.3), scale: w * 0.0068, alpha: 0.85)

        case .cloudy:
            let clouds: [(y: Double, speed: Double, scale: Double, offset: Double)] = [
                (0.2, 4, 0.0034, 0), (0.42, 7, 0.0028, 40), (0.6, 3, 0.0032, 90)
            ]
            for c in clouds {
                drawCloud(ctx, at: CGPoint(x: wrap(t * c.speed + c.offset, w + 80) - 40, y: h * c.y),
                          scale: w * c.scale * 3, alpha: 0.9, tint: Color(hex: 0xEEF1F4))
            }

        case .rainy:
            drawCloud(ctx, at: CGPoint(x: w * 0.3, y: h * 0.14), scale: w * 0.0100, alpha: 0.85, tint: Color(hex: 0xC5CCD5))
            drawCloud(ctx, at: CGPoint(x: w * 0.78, y: h * 0.2), scale: w * 0.0085, alpha: 0.8, tint: Color(hex: 0xBAC2CC))
            var rain = Path()
            for i in 0..<26 {
                let x = Double((i * 37) % Int(max(w, 1))) + sin(Double(i)) * 6
                let y = wrap(t * 150 + Double(i) * 53, h + 20) - 10
                rain.move(to: CGPoint(x: x, y: y))
                rain.addLine(to: CGPoint(x: x - 2.5, y: y + 9))
            }
            ctx.stroke(rain, with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }

        // 바깥 나무 덤불 (창 아래쪽)
        let bushes: [(x: Double, r: Double, dy: Double, dark: Bool)] = [
            (0.06, 0.15, 4, true), (0.26, 0.13, 0, false), (0.5, 0.11, 6, true), (0.74, 0.15, 2, false), (0.96, 0.13, 6, true)
        ]
        for b in bushes {
            let r = w * b.r
            ctx.fill(Path(ellipseIn: CGRect(x: w * b.x - r, y: h - r * 0.9 + b.dy, width: r * 2, height: r * 2)),
                     with: .color(b.dark ? Color(hex: 0x5E9A55) : Color(hex: 0x7DB36B)))
        }
    }

    /// 동그라미 넷으로 만든 구름
    private func drawCloud(_ ctx: GraphicsContext, at c: CGPoint, scale s: Double, alpha: Double, tint: Color = .white) {
        var p = Path()
        let parts: [(dx: Double, dy: Double, r: Double)] = [(-18, 2, 11), (-4, -6, 14), (12, -1, 12), (24, 4, 9)]
        for part in parts {
            let r = part.r * s
            p.addEllipse(in: CGRect(x: c.x + part.dx * s - r, y: c.y + part.dy * s - r, width: r * 2, height: r * 2))
        }
        p.addRoundedRect(in: CGRect(x: c.x - 26 * s, y: c.y, width: 52 * s, height: 10 * s),
                         cornerSize: CGSize(width: 5 * s, height: 5 * s))
        ctx.fill(p, with: .color(tint.opacity(alpha)))
    }

    private func wrap(_ v: Double, _ m: Double) -> Double {
        guard m > 0 else { return 0 }
        let r = v.truncatingRemainder(dividingBy: m)
        return r < 0 ? r + m : r
    }

    // MARK: 커튼

    private func curtain(t: Double, left: Bool) -> some View {
        let swing = sin(t * (weather == .breezy ? 1.6 : 0.8) + (left ? 0 : 1.3)) * weather.curtainSway
        return CurtainShape(left: left)
            .fill(Color(hex: 0xFFF8EC).opacity(0.72))
            .overlay(CurtainShape(left: left).stroke(Color(hex: 0xE8DCC6), lineWidth: 1))
            .rotationEffect(.degrees(left ? swing : -swing), anchor: left ? .topLeading : .topTrailing)
            .allowsHitTesting(false)
    }

    // MARK: 작은 날씨 표시

    @ViewBuilder
    private func mark(t: Double) -> some View {
        switch weather {
        case .sunny:
            // 반짝 — 짧은 선 둘
            Path { p in
                p.move(to: CGPoint(x: 0, y: 8)); p.addLine(to: CGPoint(x: 6, y: 0))
                p.move(to: CGPoint(x: 6, y: 13)); p.addLine(to: CGPoint(x: 14, y: 10))
            }
            .stroke(Color(hex: 0xF2C94C), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .frame(width: 14, height: 14)
            .opacity(0.6 + 0.4 * sin(t * 3))
        case .cloudy:
            Path { p in
                p.move(to: CGPoint(x: 2, y: 0)); p.addLine(to: CGPoint(x: 6, y: 6))
                p.move(to: CGPoint(x: 9, y: 2)); p.addLine(to: CGPoint(x: 13, y: 7))
            }
            .stroke(Palette.textTertiary.opacity(0.7), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            .frame(width: 14, height: 10)
        case .rainy:
            // 작은 한숨 — 빙글 선
            SpiralShape()
                .stroke(Palette.textTertiary.opacity(0.75), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                .frame(width: 14, height: 14)
                .rotationEffect(.radians(t * 1.5))
        case .breezy:
            HeartShape()
                .fill(Palette.blush)
                .frame(width: 13, height: 12)
                .offset(y: -4 * sin(t * 2))
        }
    }
}

/// 얇은 커튼 — 위는 곧고 아래는 물결치며 바깥쪽으로 퍼져요.
private struct CurtainShape: Shape {
    var left: Bool

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        // 왼쪽 커튼 기준으로 그린 뒤, 오른쪽은 좌우를 뒤집어요.
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: left ? rect.minX + x : rect.maxX - x, y: rect.minY + y)
        }
        p.move(to: pt(0, 0))
        p.addLine(to: pt(w * 0.78, 0))
        p.addCurve(to: pt(w * 0.42, h), control1: pt(w * 0.5, h * 0.45), control2: pt(w * 0.3, h * 0.75))
        p.addQuadCurve(to: pt(w * 0.2, h * 0.97), control: pt(w * 0.32, h * 1.02))
        p.addQuadCurve(to: pt(0, h), control: pt(w * 0.1, h * 0.94))
        p.closeSubpath()
        // 주름 선
        p.move(to: pt(w * 0.3, h * 0.05))
        p.addQuadCurve(to: pt(w * 0.22, h * 0.9), control: pt(w * 0.18, h * 0.5))
        return p
    }
}

// MARK: - 창가 꾸밈

/// 창 위에 늘어진 줄 전구
struct FairyLights: View {
    let t: Double
    private let colors: [Color] = [Color(hex: 0xF7D25A), Color(hex: 0xF4A3A0), Color(hex: 0x9FD39A), Color(hex: 0x9CC9F0)]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            var wire = Path()
            wire.move(to: CGPoint(x: 0, y: 2))
            wire.addQuadCurve(to: CGPoint(x: w / 2, y: 4), control: CGPoint(x: w / 4, y: 18))
            wire.addQuadCurve(to: CGPoint(x: w, y: 2), control: CGPoint(x: w * 3 / 4, y: 18))
            ctx.stroke(wire, with: .color(Color(hex: 0x5B5146).opacity(0.7)), lineWidth: 1)
            for i in 0..<8 {
                let x = w * (Double(i) + 0.5) / 8
                let half = x < w / 2 ? x / (w / 2) : (x - w / 2) / (w / 2)
                let y = 2 + 16 * 2 * half * (1 - half) * 0.98 + 4
                let glow = 0.55 + 0.45 * sin(t * 2.4 + Double(i) * 1.7)
                let color = colors[i % colors.count]
                ctx.fill(Path(ellipseIn: CGRect(x: x - 5, y: y - 3, width: 10, height: 10)), with: .color(color.opacity(0.25 * glow)))
                ctx.fill(Path(ellipseIn: CGRect(x: x - 2.6, y: y, width: 5.2, height: 7)), with: .color(color.opacity(0.6 + 0.4 * glow)))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 창턱의 물뿌리개
struct WateringCanArt: View {
    private let body1 = Color(hex: 0x6FA3C7)
    private let shade = Color(hex: 0x4A7FA3)

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            // 손잡이
            var handle = Path()
            handle.addArc(center: CGPoint(x: w * 0.42, y: h * 0.42), radius: h * 0.34,
                          startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false)
            ctx.stroke(handle, with: .color(shade), lineWidth: 2.4)
            // 주둥이
            var spout = Path()
            spout.move(to: CGPoint(x: w * 0.62, y: h * 0.72))
            spout.addLine(to: CGPoint(x: w * 0.96, y: h * 0.3))
            ctx.stroke(spout, with: .color(shade), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.9, y: h * 0.18, width: 5, height: 7)), with: .color(shade))
            // 몸통
            let bodyRect = CGRect(x: w * 0.12, y: h * 0.4, width: w * 0.56, height: h * 0.6)
            ctx.fill(Path(roundedRect: bodyRect, cornerRadius: 4), with: .color(body1))
            ctx.fill(Path(CGRect(x: bodyRect.minX, y: bodyRect.minY + 4, width: bodyRect.width, height: 2.5)),
                     with: .color(.white.opacity(0.4)))
        }
        .allowsHitTesting(false)
    }
}
