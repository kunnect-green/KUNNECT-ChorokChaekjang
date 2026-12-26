import SwiftUI

/// 봉투 그림. 봉인된 편지(책장 위, 홈)와 도착한 편지에 써요.
struct Envelope: View {
    /// 0 = 닫힘, 1 = 덮개가 열림
    var open: CGFloat = 0
    /// 봉투에 찍힌 봉인 색
    var seal: Color = Palette.accent

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                // 몸통
                Rectangle().fill(Palette.paper)
                // 아래 접힌 선
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h))
                    p.addLine(to: CGPoint(x: w / 2, y: h * 0.52))
                    p.addLine(to: CGPoint(x: w, y: h))
                }
                .stroke(Palette.sand, lineWidth: 1)
                // 덮개
                Path { p in
                    p.move(to: .zero)
                    p.addLine(to: CGPoint(x: w / 2, y: h * 0.58))
                    p.addLine(to: CGPoint(x: w, y: 0))
                    p.closeSubpath()
                }
                .fill(Palette.paper)
                .overlay(
                    Path { p in
                        p.move(to: .zero)
                        p.addLine(to: CGPoint(x: w / 2, y: h * 0.58))
                        p.addLine(to: CGPoint(x: w, y: 0))
                    }
                    .stroke(Palette.sand, lineWidth: 1)
                )
                .rotation3DEffect(.degrees(Double(open) * 178), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.4)
                // 봉인
                Circle()
                    .fill(seal)
                    .frame(width: w * 0.16, height: w * 0.16)
                    .position(x: w / 2, y: h * 0.56)
                    .opacity(Double(1 - open))
            }
            .overlay(Rectangle().stroke(Palette.sand, lineWidth: 1))
        }
        .aspectRatio(1.5, contentMode: .fit)
        .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
        .accessibilityHidden(true)
    }
}
