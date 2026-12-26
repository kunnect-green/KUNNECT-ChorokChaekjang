import SwiftUI
import UIKit

/// 종이 질감 바탕
/// 책 종이색 위에 결을 깔아요. 네 겹이에요.
/// 1. 고운 입자 — 종이 표면의 오돌토돌함
/// 2. 작은 얼룩 — 손바닥만 한 농담 차이
/// 3. 큰 얼룩 — 화면 절반쯤 되는, 아주 옅게 바랜 부분
/// 4. 섬유 — 종이 속 펄프 결 (짧은 것 많이, 긴 것 조금, 어두운 것과 밝은 것 섞어서)
/// 결은 처음 한 번만 코드로 그려 두고(256pt 타일), 화면마다 이어 붙여 써요. 이미지 파일이 필요 없어요.
/// 가장 어두운 점에서도 흐린 글씨(textTertiary)가 4.5:1 이상 남도록 세기를 맞췄어요.
struct PaperBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Palette.background
            .overlay {
                Image(uiImage: PaperGrain.tile)
                    .resizable(resizingMode: .tile)
                    // 밤에는 어두운 결이 묻히고 밝은 결만 보여서, 조금만 줄여요.
                    .opacity(colorScheme == .dark ? 0.75 : 1)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// 종이 결 타일을 만들어요. 같은 씨앗을 쓰니 언제 그려도 같은 무늬예요.
enum PaperGrain {
    static let tile: UIImage = make()

    private static func make() -> UIImage {
        let size = 512                 // 픽셀 (2배율 → 256pt)
        var rng = SplitMix64(seed: 0x5EED_C0DE)

        // 얼룩 격자 — 가장자리에서 이어지게 감아서, 타일 이음매가 보이지 않아요.
        let small = WrappingNoise(cells: 10, rng: &rng)
        let large = WrappingNoise(cells: 3, rng: &rng)

        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        for y in 0..<size {
            for x in 0..<size {
                let u = Double(x) / Double(size), v = Double(y) / Double(size)
                let grain = rng.nextDouble() * 2 - 1
                // 고운 입자는 가끔 진한 점이 섞이도록 세제곱을 조금 섞어요 (종이 속 티끌).
                let speck = grain * grain * grain
                let value = grain * 0.045 + speck * 0.03
                    + small.value(u, v) * 0.028
                    + large.value(u, v) * 0.022     // 대략 -0.125 ... 0.125

                let i = (y * size + x) * 4
                if value < 0 {
                    // 어두운 점 — 글씨 대비를 지키려고 5%에서 멈춰요 (미리 곱한 알파: 검정이니 RGB는 0)
                    pixels[i + 3] = UInt8(min(-value * 0.7, 0.05) * 255)
                } else {
                    // 밝은 점 — 질감은 주로 여기서 나와요. 밝아질수록 글씨 대비는 오히려 좋아져요.
                    let a = UInt8(min(value * 1.4, 0.18) * 255)
                    pixels[i] = a; pixels[i + 1] = a; pixels[i + 2] = a; pixels[i + 3] = a
                }
            }
        }

        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let image: CGImage? = pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: size, height: size,
                                      bitsPerComponent: 8, bytesPerRow: size * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx.setLineCap(.round)
            // 섬유 — 짧은 것 220개, 긴 것 24개. 타일 가장자리에 걸리지 않게 안쪽에만 그려요.
            for n in 0..<244 {
                let long = n >= 220
                let margin = long ? 60.0 : 26.0
                let x = margin + rng.nextDouble() * (Double(size) - margin * 2)
                let y = margin + rng.nextDouble() * (Double(size) - margin * 2)
                let length = long ? 40 + rng.nextDouble() * 50 : 6 + rng.nextDouble() * 22
                let angle = rng.nextDouble() * .pi
                let bend = (rng.nextDouble() - 0.5) * (long ? 22 : 10)
                let dx = cos(angle) * length, dy = sin(angle) * length
                let path = CGMutablePath()
                path.move(to: CGPoint(x: x - dx / 2, y: y - dy / 2))
                path.addQuadCurve(to: CGPoint(x: x + dx / 2, y: y + dy / 2),
                                  control: CGPoint(x: x - sin(angle) * bend, y: y + cos(angle) * bend))
                ctx.addPath(path)
                let dark = n % 4 != 0
                let alpha = long ? (dark ? 0.04 : 0.1) : (dark ? 0.05 : 0.16)
                ctx.setStrokeColor(dark ? CGColor(gray: 0.15, alpha: alpha) : CGColor(gray: 1, alpha: alpha))
                ctx.setLineWidth(long ? 0.7 : 0.8 + rng.nextDouble() * 0.9)
                ctx.strokePath()
            }
            return ctx.makeImage()
        }
        guard let image else { return UIImage() }
        return UIImage(cgImage: image, scale: 2, orientation: .up)
    }
}

/// 가장자리에서 이어지는 부드러운 값 노이즈 (-1...1)
private struct WrappingNoise {
    let cells: Int
    var grid: [Double]

    init(cells: Int, rng: inout SplitMix64) {
        self.cells = cells
        grid = (0..<(cells * cells)).map { _ in rng.nextDouble() * 2 - 1 }
    }

    func value(_ u: Double, _ v: Double) -> Double {
        let fx = u * Double(cells), fy = v * Double(cells)
        let x0 = Int(fx) % cells, y0 = Int(fy) % cells
        let x1 = (x0 + 1) % cells, y1 = (y0 + 1) % cells
        let tx = smooth(fx - floor(fx)), ty = smooth(fy - floor(fy))
        let top = grid[y0 * cells + x0] * (1 - tx) + grid[y0 * cells + x1] * tx
        let bottom = grid[y1 * cells + x0] * (1 - tx) + grid[y1 * cells + x1] * tx
        return top * (1 - ty) + bottom * ty
    }

    private func smooth(_ t: Double) -> Double { t * t * (3 - 2 * t) }
}

/// 씨앗이 같으면 늘 같은 순서로 나오는 난수
private struct SplitMix64 {
    var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func nextDouble() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

#Preview {
    PaperBackground()
}
