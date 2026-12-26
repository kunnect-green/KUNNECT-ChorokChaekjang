import SwiftUI

/// 잎과 꽃잎이 위에서 살랑살랑 내려와요 — 듀오링고의 레슨 끝 색종이를 초록책장식으로.
/// 터지거나 튀지 않고, 바람에 흔들리며 천천히 떨어지다 사라져요. 3초 뒤에는 그리기를 멈춰요.
/// '동작 줄이기'를 켠 사람에게는 보이지 않아요.
struct LeafConfetti: View {
    /// true가 되는 순간 시작해요.
    var trigger: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var finished = false

    private struct Piece {
        var x: Double        // 시작 가로 위치 (0...1)
        var delay: Double    // 시작까지(초)
        var fall: Double     // 떨어지는 속도(pt/초)
        var sway: Double     // 좌우로 흔들리는 폭(pt)
        var swaySpeed: Double
        var spin: Double     // 도는 속도(라디안/초)
        var phase: Double
        var size: Double
        var petal: Bool
        var color: Color
    }

    private static let colors: [Color] = [Palette.leaf, Palette.leafLight, Palette.blossom, Palette.sparkle, Palette.leafInk]

    /// 매번 같은 모양이 나오도록 정해 둔 조각들
    private static let pieces: [Piece] = (0..<22).map { i in
        func r(_ salt: Int) -> Double {
            let v = sin(Double(i * 97 + salt * 31) * 12.9898) * 43758.5453
            return v - floor(v)
        }
        return Piece(x: 0.05 + 0.9 * r(1), delay: 0.6 * r(2), fall: 120 + 90 * r(3), sway: 10 + 16 * r(4),
                     swaySpeed: 2 + 2 * r(5), spin: (r(6) - 0.5) * 5, phase: 6.28 * r(7), size: 9 + 7 * r(8),
                     petal: i % 3 == 0, color: colors[i % colors.count])
    }

    var body: some View {
        Group {
            if let start, !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: finished)) { context in
                    Canvas { ctx, size in
                        let elapsed = context.date.timeIntervalSince(start)
                        for piece in Self.pieces {
                            let t = elapsed - piece.delay
                            guard t > 0 else { continue }
                            let y = -16 + piece.fall * t
                            guard y < size.height + 20 else { continue }
                            let x = piece.x * size.width + sin(t * piece.swaySpeed + piece.phase) * piece.sway
                            let fade = min(1, max(0, (2.6 - t) / 0.6))
                            var c = ctx
                            c.opacity = fade
                            c.translateBy(x: x, y: y)
                            c.rotate(by: .radians(piece.phase + piece.spin * t + sin(t * piece.swaySpeed) * 0.5))
                            let s = piece.size
                            if piece.petal {
                                c.fill(Ellipse().path(in: CGRect(x: -s * 0.35, y: -s * 0.5, width: s * 0.7, height: s)),
                                       with: .color(piece.color))
                            } else {
                                // 잎 모양은 틀의 위쪽 절반에 그려져서, 세로로 두 배인 틀을 써요.
                                c.fill(LeafShape().path(in: CGRect(x: -s * 0.3, y: -s, width: s * 0.6, height: s * 2)),
                                       with: .color(piece.color))
                            }
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger, initial: true) { _, on in
            guard on, start == nil else { return }
            start = .now
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3.4))
                finished = true
            }
        }
    }
}
