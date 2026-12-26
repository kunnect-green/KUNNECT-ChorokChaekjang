import Foundation

/// 돌봄 활동 — 식물과 함께 잠깐 쉬어 가는 짧은 마음돌봄. 들여다보기를 마친 뒤 마음에 맞춰 하나를 권하고,
/// 홈의 '식물과 1분 쉬어 가기'에서도 언제든 할 수 있어요. 보상(씨앗)은 없어요. (specs/007)
/// - 연속 보너스·기한·놓친 날 표시가 없어요. (헌법 II) 모두 1분 안에 끝나요. (헌법 IV)
/// - 앱은 실제로 했는지 확인하지 않아요. 화면은 손끝·숨·시선을 잠깐 붙잡아 두는 길잡이예요.
enum CareActivity: String, CaseIterable, Identifiable {
    case soil, breath, listen, leaves, stretch, water

    var id: String { rawValue }

    /// 한 단계 — 글과 시간(초), 숨쉬기·기지개에서는 몸의 방향
    struct Step: Equatable {
        enum Motion { case inhale, exhale, up, down, still }
        var text: String
        var seconds: Double
        var motion: Motion = .still
    }

    enum Mode: Equatable {
        /// 손가락을 대고 있는 동안만 시간이 흘러요 (떼면 멈추고, 다시 대면 이어서)
        case hold(seconds: Double)
        /// 정해진 단계를 따라가요 (단계 묶음 × 반복)
        case guided(steps: [Step], loops: Int)
        /// 정해진 횟수만큼 쓰다듬어요
        case strokes(count: Int)
    }

    var title: String {
        switch self {
        case .soil: "흙 만져 보기"
        case .breath: "창밖 보며 숨 쉬기"
        case .listen: "소리에 귀 기울이기"
        case .leaves: "잎 쓰다듬기"
        case .stretch: "함께 기지개 켜기"
        case .water: "물 한 잔 마시기"
        }
    }

    /// 목록에 보이는 한 줄
    var summary: String {
        switch self {
        case .soil: "화분 흙에 손끝을 대고 촉감을 느껴 봐요"
        case .breath: "창밖을 바라보며 4초 들이쉬고 6초 내쉬기, 세 번"
        case .listen: "눈을 감고 가까운 소리부터 먼 소리까지 세어 봐요"
        case .leaves: "잎을 천천히 여덟 번 쓰다듬어요"
        case .stretch: "식물과 함께 팔을 쭉 뻗었다 내려요, 세 번"
        case .water: "식물에게 물을 주듯, 나에게도 물 한 잔"
        }
    }

    /// 활동 화면 위쪽의 안내
    var guide: String {
        switch self {
        case .soil: "진짜 화분의 흙에 손끝을 살짝 대 보세요.\n그동안 화면의 흙 위에도 손가락을 올려 두면 시간이 흘러요."
        case .breath: "창밖을 바라보며 동그라미를 따라 숨 쉬어요."
        case .listen: "눈을 감아도 괜찮아요. 끝나면 살짝 진동으로 알려 줄게요."
        case .leaves: "잎을 손가락으로 옆으로 천천히 쓸어 주세요."
        case .stretch: "식물이 기지개를 켜면 같이 팔을 위로 쭉 뻗어요."
        case .water: "물 한 잔을 들고, 화면의 컵을 누른 채 천천히 마셔요."
        }
    }

    /// 마친 뒤 식물이 건네는 말
    var afterword: String {
        switch self {
        case .soil: "흙은 촉촉했어? 보송했어?"
        case .breath: "창밖 바람이 조금 더 가까워졌어."
        case .listen: "어떤 소리가 제일 멀리 있었어?"
        case .leaves: "간지러웠어. 고마워!"
        case .stretch: "우리 둘 다 조금 길어졌다!"
        case .water: "같이 마시니까 더 시원하다."
        }
    }

    var symbol: String {
        switch self {
        case .soil: "hand.point.down.fill"
        case .breath: "wind"
        case .listen: "ear.fill"
        case .leaves: "leaf.fill"
        case .stretch: "figure.arms.open"
        case .water: "cup.and.saucer.fill"
        }
    }

    var group: EmotionGroup {
        switch self {
        case .soil: .soil
        case .breath, .water: .rain
        case .listen: .sun
        case .leaves, .stretch: .leaf
        }
    }

    /// 들여다보기를 마친 뒤, 고른 마음의 색에 맞춰 권하는 1분 돌봄 (가안 — 심리상담사 선생님 검토 필요)
    /// 햇빛 → 함께 기지개 · 잎 → 잎 쓰다듬기 · 흙 → 흙 만져 보기 · 비 → 창밖 보며 숨 쉬기
    static func suggested(for group: EmotionGroup) -> CareActivity {
        switch group {
        case .sun: .stretch
        case .leaf: .leaves
        case .soil: .soil
        case .rain: .breath
        }
    }

    var mode: Mode {
        switch self {
        case .soil: .hold(seconds: 20)
        case .water: .hold(seconds: 12)
        case .leaves: .strokes(count: 8)
        case .breath:
            .guided(steps: [Step(text: "들이쉬어요", seconds: 4, motion: .inhale),
                            Step(text: "내쉬어요", seconds: 6, motion: .exhale)], loops: 3)
        case .stretch:
            .guided(steps: [Step(text: "팔을 위로 쭉", seconds: 4, motion: .up),
                            Step(text: "천천히 내려요", seconds: 3, motion: .down)], loops: 3)
        case .listen:
            .guided(steps: [Step(text: "가까운 소리 하나", seconds: 10),
                            Step(text: "조금 먼 소리 하나", seconds: 10),
                            Step(text: "가장 먼 소리 하나", seconds: 10)], loops: 1)
        }
    }

    /// 목록에 보이는 걸리는 시간
    var durationLabel: String {
        switch mode {
        case .hold(let s): "\(Int(s))초"
        case .guided(let steps, let loops): "\(Int(steps.reduce(0) { $0 + $1.seconds } * Double(loops)))초"
        case .strokes(let n): "\(n)번"
        }
    }
}
