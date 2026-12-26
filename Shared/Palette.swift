import SwiftUI
import UIKit

/// 초록책장 색상 토큰
/// 이름 그대로 '초록색 칠을 한 나무 책장'에서 색을 가져왔어요.
/// - 책장 칠: 오래 써서 결이 보이는 깊은 초록 (주요 버튼, 강조 글씨)
/// - 종이: 살짝 누런 책 종이 (바탕), 편지지는 그보다 조금 더 따뜻하게
/// - 책등: 벽돌색·겨자색·남색 천 표지 (포인트는 벽돌색 하나만, 아껴서)
/// - 화분: 진짜 테라코타
/// 라이트 모드는 낮의 창가 책장, 다크 모드는 스탠드 하나 켠 밤의 책장이에요.
/// 글씨 색은 모두 바탕 대비 4.5:1 이상이에요.
enum Palette {
    // MARK: 의미 기반 토큰 (화면에서는 이것만 써요)
    /// 화면 바탕 — 책 종이
    static let background = dynamic(light: 0xF3F0E6, dark: 0x111915)
    /// 카드 바탕
    static let surface = dynamic(light: 0xFCFBF7, dark: 0x19231E)
    /// 살짝 들어간 바탕 (입력칸, 선택 전 칩)
    static let surfaceSunken = dynamic(light: 0xE8EBE0, dark: 0x212C26)
    /// 주요 버튼·선택된 칩의 바탕 — 책장 초록
    static let primary = dynamic(light: 0x23694A, dark: 0x7FC698)
    /// 주요 버튼 위 글씨
    static let onPrimary = dynamic(light: 0xFCFBF7, dark: 0x0D2318)
    /// 주요 버튼·칸의 아래 면 — 두툼하게 눌리는 버튼의 두께 (듀오링고식 버튼을 초록책장 색으로)
    static let primaryEdge = dynamic(light: 0x174A33, dark: 0x4F9468)
    /// 보조 면의 아래 면 (아직 오지 않은 칸, 말풍선 테두리)
    static let secondaryEdge = dynamic(light: 0xBFD3BF, dark: 0x1A2C22)
    /// 글씨·아이콘 강조, 앱 전체 tint
    static let brand = dynamic(light: 0x23694A, dark: 0x8FD1A6)
    /// 보조 강조 바탕 (보조 버튼, 배지, 기록한 날)
    static let secondary = dynamic(light: 0xDDEBDD, dark: 0x223A2D)
    /// secondary 바탕 위의 글씨·아이콘
    static let onSecondary = dynamic(light: 0x1C4F37, dark: 0xCFE8D6)
    /// 포인트 글씨 — 벽돌색 책등 (편지 머리글, 목마름 표시, 다 채운 책)
    static let accent = dynamic(light: 0x933622, dark: 0xF2967A)
    /// 편지지·책장 칸 안쪽
    static let paper = dynamic(light: 0xF7EEDB, dark: 0x2A271F)
    /// 책장 선반 (나무)
    static let sand = dynamic(light: 0xC9A97C, dark: 0x6B5A41)
    /// 본문 글씨 — 초록빛이 도는 먹색
    static let text = dynamic(light: 0x1D2621, dark: 0xE9EDE6)
    /// 보조 글씨
    static let textSecondary = dynamic(light: 0x434E47, dark: 0xB9C3BB)
    /// 흐린 글씨 — 화면 바탕·카드 위에서만 써요. 종이·입력칸 바탕 위에는 textSecondary를 써요.
    static let textTertiary = dynamic(light: 0x545E57, dark: 0x8F9A92)
    /// 구분선
    static let line = dynamic(light: 0xD9DCCF, dark: 0x2E3A33)

    // MARK: 식물 그림용 (모드와 무관하게 같은 색)
    static let leaf = Color(hex: 0x4F8F55)
    static let leafLight = Color(hex: 0x8DC07C)
    static let leafDeep = Color(hex: 0x2B5E36)
    /// 목마를 때 잎 끝 색 (살짝 바랜 올리브)
    static let leafDry = Color(hex: 0xB0AE6A)
    /// 테라코타 화분
    static let pot = Color(hex: 0xC66B45)
    static let potShade = Color(hex: 0x9C4C2E)
    static let soil = Color(hex: 0x4A3324)
    /// 꽃잎과 꽃술
    static let blossom = Color(hex: 0xF4B3A2)
    static let blossomCenter = Color(hex: 0xF2CF63)
    /// 얼굴 (눈·입)과 볼
    static let face = Color(hex: 0x2A1A12)
    static let blush = Color(hex: 0xF0907A)
    /// 반짝임 (축하할 때)
    static let sparkle = Color(hex: 0xF2CF63)

    // MARK: 감정 카드 색 (식물의 환경에서 따온 네 가지)
    /// 책등·색 띠에 쓰는 진한 색
    static let sunInk = Color(hex: 0xD3A13A)
    static let leafInk = Color(hex: 0x4F8F55)
    static let soilInk = Color(hex: 0x8A5B3F)
    static let rainInk = Color(hex: 0x5E7C90)
    /// 카드 바탕에 쓰는 옅은 색 (위에 본문 글씨가 올라가요)
    static let sunWash = dynamic(light: 0xF2DFA8, dark: 0x54461E)
    static let leafWash = dynamic(light: 0xCFE2C4, dark: 0x2B4733)
    static let soilWash = dynamic(light: 0xE4CFBA, dark: 0x4A382B)
    static let rainWash = dynamic(light: 0xCDD9DF, dark: 0x2E404B)
    /// 사진 인화지의 흰 테두리
    static let print = dynamic(light: 0xFFFEFA, dark: 0xE9E6DC)
    /// 나무 선반의 그늘진 면
    static let sandShade = dynamic(light: 0xA98A60, dark: 0x4E412F)

    /// 책등 색 — 실제 책장처럼 천 표지 색을 섞었어요 (초록·벽돌·겨자·남색·올리브)
    static let bookSpines: [Color] = [
        Color(hex: 0x23694A), Color(hex: 0xA6402A), Color(hex: 0xD3A13A), Color(hex: 0x2F4A6B), Color(hex: 0x7A8450)
    ]

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
