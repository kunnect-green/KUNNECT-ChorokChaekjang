import UIKit
import ImageIO

/// 사진은 긴 변 1600px, JPEG로 줄여서 기기 안에만 저장해요.
enum PhotoTool {
    /// 저장·미리 보기에 쓰는 사진의 긴 변(px)
    static let maxSide: CGFloat = 1600

    /// 긴 변이 maxSide를 넘지 않게 줄인 크기
    static func fittingSize(_ size: CGSize, maxSide: CGFloat = maxSide) -> CGSize {
        let scale = min(1, maxSide / max(size.width, size.height, 1))
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    /// 사진 데이터를 원본으로 풀지 않고, 필요한 크기로 바로 줄여서 풀어요. (메인 스레드 밖에서 부르세요)
    static func downsample(_ data: Data, maxPixels: CGFloat) -> UIImage? {
        let options: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, options as CFDictionary) else { return nil }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, Int(maxPixels))
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    static func compress(_ image: UIImage, maxSide: CGFloat = maxSide, quality: CGFloat = 0.72) -> Data? {
        let target = fittingSize(image.size, maxSide: maxSide)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    /// 가운데를 기준으로 원하는 비율(가로 ÷ 세로)로 잘라요. 카메라 화면에서 본 구도와 같게 저장하려고 써요.
    static func centerCrop(_ image: UIImage, aspect: CGFloat) -> UIImage {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        var target = size
        if size.width / size.height > aspect {
            target.width = size.height * aspect
        } else {
            target.height = size.width / aspect
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(at: CGPoint(x: (target.width - size.width) / 2, y: (target.height - size.height) / 2))
        }
    }

    /// 위젯에 넘길 작은 사진
    static func thumbnailData(_ data: Data, maxPixels: CGFloat = 600) -> Data? {
        downsample(data, maxPixels: maxPixels)?.jpegData(compressionQuality: 0.7)
    }
}
