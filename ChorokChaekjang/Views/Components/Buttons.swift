import SwiftUI

/// 화면에 하나뿐인 주요 버튼 — 듀오링고의 두툼한 버튼을 초록책장 색으로 옮겼어요.
/// 아래에 짙은 면(두께)이 살짝 보이고, 손이 닿는 순간 윗면이 내려가 그 면을 덮어요. 떼면 스프링으로 올라와요.
/// 그림자 대신 면의 차이로만 두께를 내서, 기획서의 "그림자 대신 얇은 선과 면의 차이" 무드를 지켜요.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 아래 면의 두께(pt)
    private let depth: CGFloat = 4

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return PressTracker(isPressed: configuration.isPressed) { pressed in
            configuration.label
                .font(Typo.headline)
                .foregroundStyle(Palette.onPrimary)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Palette.primary, in: shape)
                .offset(y: pressed && !reduceMotion ? depth : 0)
                .background(alignment: .bottom) {
                    shape.fill(Palette.primaryEdge)
                        .frame(height: 54)
                        .offset(y: depth)
                }
                .padding(.bottom, depth)
                // 윗면·아래 면을 한 장으로 합친 뒤 흐리게 해요. (따로 흐리면 아래 면이 윗면 뒤로 비쳐 보여요)
                .compositingGroup()
                .opacity(isEnabled ? (pressed && reduceMotion ? 0.8 : 1) : 0.35)
        }
    }
}

/// 글씨만 있는 보조 버튼 (건너뛰기, 다시 찍기 등). 누를 수 있는 곳은 44pt를 지켜요.
struct QuietButtonStyle: ButtonStyle {
    var color: Color = Palette.brand
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .foregroundStyle(color.opacity(isEnabled ? 1 : 0.4))
            .frame(minHeight: 44)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.55 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// 두툼한 면 — 윗면 아래로 짙은 면이 depth만큼 보여요. (권 배너, 칸 카드)
struct ChunkySurface<S: Shape>: ViewModifier {
    var shape: S
    var face: Color
    var edge: Color
    var depth: CGFloat = 4
    var stroke: Color? = nil

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(edge).offset(y: depth)
                    shape.fill(face)
                    if let stroke { shape.stroke(stroke, lineWidth: 1.5) }
                }
            }
            .padding(.bottom, depth)
    }
}

extension View {
    func chunky<S: Shape>(_ shape: S, face: Color, edge: Color, depth: CGFloat = 4, stroke: Color? = nil) -> some View {
        modifier(ChunkySurface(shape: shape, face: face, edge: edge, depth: depth, stroke: stroke))
    }
}

/// 동그란 두툼한 칸 버튼 — 누르면 윗면이 내려가 아래 면을 덮고, 놓으면 통 튀어 올라와요. (길 위의 칸, 장 넘김 버튼)
struct ChunkyCircleStyle: ButtonStyle {
    var edge: Color
    /// 아래 면을 이만큼 어둡게 (0...1)
    var darken: Double = 0
    var depth: CGFloat = 5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        PressTracker(isPressed: configuration.isPressed) { pressed in
            configuration.label
                .offset(y: pressed && !reduceMotion ? depth : 0)
                .background {
                    Circle().fill(edge)
                        .overlay(Circle().fill(Color.black.opacity(darken)))
                        .offset(y: depth)
                }
                .opacity(pressed && reduceMotion ? 0.75 : 1)
        }
    }
}

/// 네모난 두툼한 버튼 — 윗면(face) 아래로 짙은 면(edge)이 보이고, 누르면 윗면이 그 면까지 내려가요.
/// (권 배너의 책 버튼, 칸 말풍선의 '이 권 펼쳐 보기')
struct ChunkyButtonStyle: ButtonStyle {
    var face: Color
    var edge: Color
    var stroke: Color? = nil
    /// 윗면이 반투명일 때 아래 면이 비치지 않게 먼저 칠하는 색
    var base: Color? = nil
    var cornerRadius: CGFloat = 12
    var depth: CGFloat = 4
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return PressTracker(isPressed: configuration.isPressed) { pressed in
            configuration.label
                .background {
                    if let base { shape.fill(base) }
                    shape.fill(face)
                    if let stroke { shape.stroke(stroke, lineWidth: 1.5) }
                }
                .offset(y: pressed && !reduceMotion ? depth : 0)
                .background { shape.fill(edge).offset(y: depth) }
                .padding(.bottom, depth)
                .compositingGroup()
                .opacity(isEnabled ? (pressed && reduceMotion ? 0.8 : 1) : 0.4)
        }
    }
}

// MARK: - 눌림 추적

/// 버튼이 눌린 모습을 정해 줘요. 듀오링고 버튼처럼
/// - 손이 닿는 순간 바로 내려가고(0.06초), 놓으면 스프링으로 통 튀어 올라와요.
/// - 아주 짧게 톡 쳐도 눌린 모습을 잠깐(0.11초)은 보여 줘요.
struct PressTracker<Content: View>: View {
    let isPressed: Bool
    let content: (Bool) -> Content

    init(isPressed: Bool, @ViewBuilder content: @escaping (Bool) -> Content) {
        self.isPressed = isPressed
        self.content = content
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var down = false
    @State private var pressedAt = Date.distantPast

    var body: some View {
        content(shown)
            .onChange(of: isPressed) { _, pressed in
                down = pressed
                if pressed {
                    pressedAt = .now
                    withAnimation(reduceMotion ? nil : Motion.pressIn) { shown = true }
                } else {
                    releaseSoon()
                }
            }
    }

    private func releaseSoon() {
        let wait = max(0, Motion.minimumPress - Date.now.timeIntervalSince(pressedAt))
        Task { @MainActor in
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !down else { return }
            withAnimation(reduceMotion ? nil : Motion.pressOut) { shown = false }
        }
    }
}

extension Color {
    /// 같은 색을 amount(0...1)만큼 어둡게 — 두툼한 버튼의 아래 면에 써요.
    func darkened(_ amount: CGFloat) -> Color {
        var h: CGFloat = 0, sat: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(self).getHue(&h, saturation: &sat, brightness: &b, alpha: &a) else { return self }
        return Color(hue: h, saturation: min(sat * 1.05, 1), brightness: b * (1 - amount), opacity: a)
    }
}
