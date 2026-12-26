import Foundation

/// 들여다보며 "오늘 해 준 돌봄" — 식물 기록과 마음 기록을 한 흐름으로 잇는 고리예요. (specs/007)
/// 여러 개 고를 수 있고, 하나도 고르지 않아도 돼요. 잘했다/못했다를 매기지 않아요.
enum PlantCare: String, CaseIterable, Identifiable {
    case water, soil, leaves, light, look

    var id: String { rawValue }

    var label: String {
        switch self {
        case .water: "물을 줬어요"
        case .soil: "흙을 만져 봤어요"
        case .leaves: "잎을 닦아 줬어요"
        case .light: "자리를 옮겨 줬어요"
        case .look: "가만히 바라봤어요"
        }
    }

    /// 책·기록에 쓰는 짧은 말
    var short: String {
        switch self {
        case .water: "물 주기"
        case .soil: "흙 만지기"
        case .leaves: "잎 닦기"
        case .light: "자리 옮기기"
        case .look: "바라보기"
        }
    }

    var symbol: String {
        switch self {
        case .water: "drop"
        case .soil: "hand.point.down"
        case .leaves: "leaf"
        case .light: "sun.max"
        case .look: "eye"
        }
    }

    /// 식물이 받아 주는 말 (반말, 가안)
    var thanks: String {
        switch self {
        case .water: "물 고마워. 뿌리까지 시원해."
        case .soil: "흙을 만져 줬구나. 손끝 따뜻했어."
        case .leaves: "잎을 닦아 줘서 숨쉬기 편해."
        case .light: "새 자리 마음에 들어."
        case .look: "가만히 봐 줘서 고마워."
        }
    }

    static func parse(_ raw: String) -> [PlantCare] {
        raw.split(separator: ",").compactMap { PlantCare(rawValue: String($0)) }
    }

    static func encode(_ list: [PlantCare]) -> String {
        allCases.filter(list.contains).map(\.rawValue).joined(separator: ",")
    }
}
