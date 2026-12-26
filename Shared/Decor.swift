import SwiftUI

// MARK: - 꾸밈 아이템

/// 씨앗으로 들이는 꾸밈. 들이면 미리 정해진 자리·모양으로 나타나요. (이용자가 옮기거나 고르지 않아요)
/// 위젯에서도 식물 그림을 쓰기 때문에 Shared에 두었어요. 위젯에는 꾸밈을 넘기지 않아요.
enum DecorItem: String, CaseIterable, Identifiable, Hashable {
    // 식물
    case ribbon, flowerPin, scarf
    // 창가
    case wateringCan, fairyLights
    // 들판
    case dandelions, butterflies, pond, birdhouse, flowerArch

    var id: String { rawValue }

    var place: DecorPlace {
        switch self {
        case .ribbon, .flowerPin, .scarf: .plant
        case .wateringCan, .fairyLights: .window
        case .dandelions, .butterflies, .pond, .birdhouse, .flowerArch: .field
        }
    }

    var name: String {
        switch self {
        case .ribbon: "리본"
        case .flowerPin: "꽃 핀"
        case .scarf: "목도리"
        case .wateringCan: "물뿌리개"
        case .fairyLights: "줄 전구"
        case .dandelions: "민들레"
        case .butterflies: "나비"
        case .pond: "작은 연못"
        case .birdhouse: "새집"
        case .flowerArch: "꽃 아치"
        }
    }

    /// 어디에 어떻게 생기는지
    var detail: String {
        switch self {
        case .ribbon: "화분 앞에 작은 리본을 달아요"
        case .flowerPin: "잎 끝에 꽃 한 송이를 꽂아요"
        case .scarf: "화분 테두리에 포근한 목도리를 둘러요"
        case .wateringCan: "창턱 오른쪽에 물뿌리개를 놓아요"
        case .fairyLights: "창 위에 반짝이는 전구를 걸어요"
        case .dandelions: "들판 위쪽에 민들레가 피어요"
        case .butterflies: "나비 두 마리가 산책로를 날아다녀요"
        case .pond: "들판 오른쪽에 연잎 뜬 연못이 생겨요"
        case .birdhouse: "나무 옆에 새집이 서고 작은 새가 와요"
        case .flowerArch: "산책로 입구에 꽃 아치가 세워져요"
        }
    }

    /// 씨앗 값 — 한 번 들여다보면 씨앗 10개
    var price: Int {
        switch self {
        case .dandelions: 10
        case .ribbon, .wateringCan, .butterflies: 20
        case .flowerPin, .pond: 30
        case .scarf, .fairyLights, .birdhouse: 40
        case .flowerArch: 60
        }
    }
}

enum DecorPlace: String, CaseIterable, Identifiable {
    case plant, window, field

    var id: String { rawValue }

    var title: String {
        switch self {
        case .plant: "식물"
        case .window: "창가"
        case .field: "들판"
        }
    }
}

extension EnvironmentValues {
    /// 지금 보여 줄 꾸밈 (홈에서 넣어 줘요)
    @Entry var decor: Set<DecorItem> = []
    /// 도서관 사서일 때 쓰는 동그란 안경
    @Entry var librarianGlasses: Bool = false
}
