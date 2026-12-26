import SwiftUI

/// 감정 카드의 색 그룹 — 식물의 환경에서 이름을 따 왔어요.
/// 힘든 감정도 '식물에게 필요한 날씨'처럼 느끼도록, 좋고 나쁨의 순서를 두지 않아요.
enum EmotionGroup: String, CaseIterable, Identifiable {
    case sun, leaf, soil, rain
    var id: String { rawValue }

    var label: String {
        switch self {
        case .sun: return "햇빛"
        case .leaf: return "잎"
        case .soil: return "흙"
        case .rain: return "비"
        }
    }

    /// 책등·색 띠
    var ink: Color {
        switch self {
        case .sun: return Palette.sunInk
        case .leaf: return Palette.leafInk
        case .soil: return Palette.soilInk
        case .rain: return Palette.rainInk
        }
    }

    /// 카드 바탕
    var wash: Color {
        switch self {
        case .sun: return Palette.sunWash
        case .leaf: return Palette.leafWash
        case .soil: return Palette.soilWash
        case .rain: return Palette.rainWash
        }
    }

    var emotions: [Emotion] { Emotion.allCases.filter { $0.group == self } }
}

/// 감정 카드 16장 (초안 — 최종 목록은 치료사 검토를 받아요)
enum Emotion: String, CaseIterable, Identifiable, Codable {
    case joy, flutter, proud, grateful
    case calm, relief, ease, steady
    case tired, listless, lonely, hurt
    case anxious, restless, stuffy, irritated

    var id: String { rawValue }

    var label: String {
        switch self {
        case .joy: return "기쁨"
        case .flutter: return "설렘"
        case .proud: return "뿌듯함"
        case .grateful: return "고마움"
        case .calm: return "평온"
        case .relief: return "안도"
        case .ease: return "여유"
        case .steady: return "담담함"
        case .tired: return "지침"
        case .listless: return "무기력"
        case .lonely: return "외로움"
        case .hurt: return "서운함"
        case .anxious: return "불안"
        case .restless: return "초조"
        case .stuffy: return "답답함"
        case .irritated: return "짜증"
        }
    }

    var group: EmotionGroup {
        switch self {
        case .joy, .flutter, .proud, .grateful: return .sun
        case .calm, .relief, .ease, .steady: return .leaf
        case .tired, .listless, .lonely, .hurt: return .soil
        case .anxious, .restless, .stuffy, .irritated: return .rain
        }
    }
}

/// "이 식물은 어떤 기분일까요?" — 식물에 마음을 비춰 보는 질문의 보기
struct PlantMood: Identifiable, Hashable {
    let id: String
    /// "○○는 …" 뒤에 이어지는 말
    let text: String
    let group: EmotionGroup

    static let all: [PlantMood] = [
        PlantMood(id: "sunny", text: "햇빛을 잘 받은 것 같아요", group: .sun),
        PlantMood(id: "sprout", text: "새 잎을 내려는 것 같아요", group: .sun),
        PlantMood(id: "comfy", text: "편안해 보여요", group: .leaf),
        PlantMood(id: "same", text: "그냥 그대로인 것 같아요", group: .leaf),
        PlantMood(id: "thirsty", text: "조금 목말라 보여요", group: .soil),
        PlantMood(id: "droop", text: "축 처져 보여요", group: .soil),
        PlantMood(id: "curl", text: "움츠러든 것 같아요", group: .rain),
        PlantMood(id: "air", text: "바람을 쐬고 싶어 보여요", group: .rain)
    ]

    static func find(_ id: String) -> PlantMood? { all.first { $0.id == id } }
}

extension EmotionGroup {
    /// 마음 색(ink) 위에 놓는 글씨 색 — 햇빛(노랑)은 밝아서 먹색, 나머지는 흰색 (대비 4.5:1 안팎)
    var onInk: Color {
        self == .sun ? Color(hex: 0x1D2621) : .white
    }
}
