import SwiftUI

// MARK: - 저장된 사진
/// 저장된 사진을 필요한 크기로 줄여서 한 번만 풀어요.
/// 화면이 다시 그려질 때마다 원본을 새로 풀지 않아서, 책을 넘길 때 버벅이지 않아요.
struct StoredPhoto<Placeholder: View>: View {
    let data: Data?
    /// 사진을 다시 풀지 판단하는 값 (보통 그 칸의 id)
    let id: AnyHashable
    /// 화면에 보일 가장 긴 변(pt)
    let maxPoints: CGFloat
    @ViewBuilder var placeholder: Placeholder

    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        }
        .task(id: id) {
            guard let data else { image = nil; return }
            let pixels = maxPoints * displayScale
            // 사진을 푸는 일은 메인 스레드 밖에서 해요.
            image = await Task.detached(priority: .userInitiated) {
                PhotoTool.downsample(data, maxPixels: pixels)
            }.value
        }
    }
}

/// 인화한 사진 한 장 — 흰 테두리와 옅은 그림자, 살짝 기울인 각도
/// 사진이 없는 칸은 그 주의 감정 색 종이가 대신 놓여요.
struct PhotoPrint: View {
    let data: Data?
    let id: AnyHashable
    var width: CGFloat
    /// 사진이 없을 때 대신 보여 줄 색
    var fallback: Color = Palette.surfaceSunken
    var tilt: Double = 0
    var border: CGFloat = 6

    static let aspect: CGFloat = 4.0 / 5.0

    var body: some View {
        let inner = width - border * 2
        StoredPhoto(data: data, id: id, maxPoints: max(inner, 1) / Self.aspect) {
            fallback
        }
        .frame(width: inner, height: inner / Self.aspect)
        .clipped()
        .padding(border)
        .background(Palette.print)
        .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
        .rotationEffect(.degrees(tilt))
        .accessibilityHidden(true)
    }
}
