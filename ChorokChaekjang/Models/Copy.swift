import Foundation

// MARK: - 조사 (이/가, 을/를, 은/는)
enum Josa {
    /// 마지막 글자에 받침이 있으면 withBatchim, 없으면 without을 골라요.
    static func pick(_ word: String, _ withBatchim: String, _ without: String) -> String {
        guard let last = word.unicodeScalars.last else { return without }
        let v = last.value
        if (0xAC00...0xD7A3).contains(v) {
            return (v - 0xAC00) % 28 == 0 ? without : withBatchim
        }
        // 숫자·영문 등은 자연스러운 쪽으로
        return "013678LMNlmn".unicodeScalars.contains(last) ? withBatchim : without
    }

    static func attach(_ word: String, _ withBatchim: String, _ without: String) -> String {
        word + pick(word, withBatchim, without)
    }
}

// MARK: - 화면 문구
/// 문구 원칙: "기록하세요", "놓쳤어요", "연속 n일" 같은 과제·실패의 말은 쓰지 않아요.
/// 안내는 식물을 주어로 한 질문으로 써요.
enum Copy {
    static func weeklyQuestion(_ name: String) -> String { "요즘 \(Josa.attach(name, "은", "는")) 어떤가요?" }
    static func returning(_ name: String) -> String { "다시 왔네요. \(Josa.attach(name, "은", "는")) 잘 지내고 있었어요?" }
    static func letterArrived(_ name: String) -> String { "\(Josa.attach(name, "이", "가")) 편지를 가져왔어요" }
    static func keeping(_ name: String) -> String { "\(Josa.attach(name, "이", "가")) \(Cycle.letterSpan) 동안 편지를 맡아둘게요" }
    static func plantFeeling(_ name: String) -> String { "\(Josa.attach(name, "은", "는")) 오늘 어때 보여요?" }
    static func plantFeelingFirst(_ name: String) -> String { "\(Josa.attach(name, "은", "는")) 오늘 어떤 기분일 것 같아요?" }
    static let andMe = "그럼 나는요?"
    static let cameraHint = "지난번과 같은 자리에서 찍어 보세요"
    static let cameraHintFirst = "화분이 놓인 자리와 빛까지 함께 담아 보세요"
    static let lineTitle = "남기고 싶은 말이 있다면"

    // MARK: 핵심 경험 (대표님 피드백 1·3 — 앱을 열면 바로 보이게)
    /// 초록책장이 주는 경험을 한 문장으로
    static let coreExperience = "식물을 들여다보는 1분,\n내 마음도 함께 들여다봐요"
    struct IntroPoint { let symbol: String; let title: String; let detail: String }
    static let introPoints: [IntroPoint] = [
        IntroPoint(symbol: "camera", title: "식물을 살피고",
                   detail: "사진 한 장, 오늘의 식물 상태, 오늘 해 준 돌봄을 남겨요."),
        IntroPoint(symbol: "heart", title: "내 마음을 비춰 보고",
                   detail: "식물 곁에서 지금 마음을 한 장 골라요. 식물은 판단하지 않고 받아 줘요."),
        IntroPoint(symbol: "books.vertical", title: "한 권으로 쌓아요",
                   detail: "들여다본 순간이 한 칸, 네 칸이 모이면 한 권. 매일 하지 않아도 괜찮아요.")
    ]
    /// 홈의 큰 버튼
    static func lookInButton(_ name: String) -> String { "\(Josa.attach(name, "을", "를")) 들여다보기" }
    static let lookInButtonDetail = "사진 · 식물 상태 · 내 마음, 1분"
    static let careSuggestTitle = "식물과 1분 쉬어 갈래요?"
    static let careBoardTitle = "식물과 1분 쉬어 가기"

    static func slotFilled(_ slot: Int) -> String { "이번 권의 \(slot)번째 칸이 채워졌어요" }
    static let bookDone = "한 권이 완성됐어요"

    static func plantMoodSentence(_ name: String, _ mood: PlantMood) -> String {
        "\(Josa.attach(name, "은", "는")) \(mood.text)"
    }

    static func letterCountdown(days: Int) -> String {
        days == 0 ? "편지가 오늘 도착해요" : "편지 도착까지 \(days)일"
    }

    /// 편지의 시작 문장 — 백지 대신 셋 중 하나를 골라요.
    static func starters(first: Bool) -> [String] {
        [
            first ? "식물과 함께 시작하는 오늘, 기억하고 싶은 건…" : "지난 \(Cycle.letterSpan) 동안 기억하고 싶은 건…",
            "힘든 날의 나에게 해주고 싶은 말은…",
            "\(Cycle.letterSpan) 뒤에도 이것만은 하고 있었으면…"
        ]
    }

    /// 알림
    static func weeklyNotification(_ name: String) -> (title: String, body: String) {
        (name, weeklyQuestion(name))
    }

    /// 홈 아래의 링크 — 이야기할 수 있는 곳(상담 전화)이 있는 화면으로 가요.
    static let helpLink = "마음이 많이 힘들 때 도움받을 곳"

    /// 시작하기의 알림 시간 고르기
    static func notifyQuestion(_ name: String) -> String { "언제 \(name)의\n안부를 받아 볼까요?" }
    static func notifyNote(_ name: String) -> String {
        "일주일에 한 번까지만, 고른 때에 \(Josa.attach(name, "이", "가")) 안부를 물어요. 그 주에 이미 들여다봤다면 보내지 않아요. 편지가 도착한 날에도 알려 줘요."
    }

    static func letterNotification(_ name: String) -> (title: String, body: String) {
        (letterArrived(name), "\(Cycle.letterSpan) 전의 내가 쓴 편지예요.")
    }
}

// MARK: - 위기 표현
/// 한 줄이나 편지에 위기 표현이 보이면, 분석하거나 판단하지 않고 상담 창구만 안내해요.
enum CareCheck {
    /// ⚠️ 목록은 치료사 검토 전 가안이에요.
    private static let keywords = [
        "죽고 싶", "죽고싶", "자살", "자해", "사라지고 싶", "사라지고싶",
        "살기 싫", "살기싫", "끝내고 싶", "끝내고싶", "없어지고 싶", "없어지고싶", "죽어버리"
    ]

    static func needsCare(_ text: String) -> Bool {
        keywords.contains { text.contains($0) }
    }
}

// MARK: - 도움받을 곳 (항상 보이게)
enum HelpResource {
    static let note = "초록책장은 진단이나 치료를 하지 않는 기록 도구예요."

    struct Line: Identifiable {
        let name: String
        let number: String
        let detail: String
        var id: String { number }
        var url: URL? { URL(string: "tel://" + number.replacingOccurrences(of: "-", with: "")) }
    }

    /// 위기 표현이 보일 때 맨 위에 보여 주는 24시간 연락처
    enum Crisis {
        static let title = "지금 많이 힘들다면"
        static let lines = [
            Line(name: "자살예방 상담전화", number: "109", detail: "24시간 · 언제든 이야기할 수 있어요"),
            Line(name: "정신건강 위기상담전화", number: "1577-0199", detail: "24시간 · 가까운 정신건강복지센터로 이어져요")
        ]
        static let emergencyNote = "위급한 상황이라면 112 또는 119에 바로 연락해 주세요."
    }

    /// 지금 바로 이야기할 수 있는 곳 — 그린테라피
    enum GreenTherapy {
        static let name = "그린테라피"
        static let phone = ""
        static let website = "https://www.greentherapy.kr"
        static let address = "경기도 성남시 수정구 성남대로 1182 kt빌딩 5,6층"
        /// 지도 핀과 지도 앱 검색에 쓰는 주소 (층수만 빼요)
        static let searchAddress = "경기도 성남시 수정구 성남대로 1182 kt빌딩"
        /// ⚠️ 건물의 정확한 좌표 (위도, 경도). Apple 지도는 '성남대로 1182'의 건물 번호까지 찾지 못해서
        /// 도로 어딘가에 핀이 꽂혀요. 지도 앱에서 건물을 길게 눌러 나온 좌표를 여기에 넣어 주세요.
        /// 비어 있으면 주소 검색 결과를 넓게 보여 줘요.
        static let coordinate: (latitude: Double, longitude: Double)? = nil

        static var phoneURL: URL? { nil }
        static var websiteURL: URL? { URL(string: website) }
        /// Apple 지도 앱에서 주소로 열기
        static var mapsURL: URL? {
            var comps = URLComponents(string: "https://maps.apple.com/")
            comps?.queryItems = [URLQueryItem(name: "q", value: searchAddress)]
            return comps?.url
        }
    }
}

// MARK: - 식물의 말 (말풍선)
/// 식물은 기획서의 편지처럼 반말로, 다정하게 말해요. 화면 안내(존댓말)와 목소리를 나눠요.
/// 평가("잘했어"), 재촉("왜 안 왔어"), 진단하는 말은 쓰지 않아요.
/// ⚠️ 모두 가안이에요 — 대표님·심리상담사 선생님 검토 후 고쳐 주세요.
enum PlantTalk {
    // MARK: 홈
    static let weekly = "생각날 때 나 좀 봐 줄래?"
    static let returning = "오랜만이야! 나는 여기서 잘 지내고 있었어."
    static let shelvedThisWeek = "봐 줘서 고마워. 또 생각나면 들러 줘!"
    static let letterArrived = "편지 가져왔어! 같이 열어 볼래?"
    static let bookWaiting = "한 권이 다 찼어. 편지가 오면 같이 열자!"
    /// 식물과 1분 쉬어 가기 (가안)
    static let careInvite = "같이 잠깐 쉬어 갈래? 1분이면 돼."
    static let hello = "반가워! 나랑 책 한 권 만들어 볼래?"
    static let farewell = "고마웠어. 우리 책장은 그대로 있어."

    // MARK: 들여다보기
    static let askPlantMood = "오늘 나는 어때 보여?"
    static let askMyMood = "그럼 너는? 마음이 머문 책을 골라 줘."
    static let askTodayMood = "오늘 너의 마음이 머문 책을 골라 줄래?"
    static let shelved = "한 칸 꽂았다! 들여다봐 줘서 고마워."

    /// 들여다보기를 마친 뒤 식물의 답 — 식물의 상태와 내 마음을 한 문장씩 이어서 비춰요. (판단 없이)
    static func reply(plantMoodID: String, care: [PlantCare], emotion: Emotion) -> String {
        var parts: [String] = []
        if let first = care.first(where: { $0 != .look }) {
            parts.append(first.thanks)
        } else if !plantMoodID.isEmpty {
            parts.append(plantMoodReply(plantMoodID))
        } else {
            parts.append("가만히 봐 줘서 고마워.")
        }
        parts.append(mirror(emotion, day: true))
        return parts.joined(separator: " ")
    }
    static let bookDone = "한 권이 다 찼어! 같이 채워 줘서 고마워."

    /// "○○는 어떤 기분일 것 같아요?"에 고른 답을 식물이 받아 주는 말
    static func plantMoodReply(_ id: String) -> String {
        switch id {
        case "sunny": "햇빛이 좋았나 봐. 잎이 따뜻해."
        case "sprout": "새 잎이 올라오려나? 나도 궁금해."
        case "comfy": "편안해 보였구나. 지금 이 자리가 좋아."
        case "same": "그대로인 것도 괜찮아. 천천히 자라는 중이야."
        case "thirsty": "목말라 보였구나. 흙을 한번 만져 봐 줄래?"
        case "droop": "조금 처져 보였구나. 나도 쉬어 가는 중이야."
        case "curl": "움츠러들어 보였구나. 잎을 살짝 오므리고 있었어."
        case "air": "바람이 그리웠나 봐. 창문을 잠깐 열어 줄래?"
        default: "잘 봐 줘서 고마워."
        }
    }

    /// 고른 마음을 따라 비추는 말 — 좋고 나쁨 없이, 식물이 같은 쪽으로 몸을 기울여요. (기획서 9-3의 답장 구조)
    /// day가 true면 "…머문 하루였구나" (시작하는 날), 아니면 "…머문 한 주였구나"
    static func mirror(_ emotion: Emotion, day: Bool = false) -> String {
        let lead = "\(Josa.attach(emotion.label, "이", "가")) 머문 \(day ? "하루" : "한 주")였구나."
        switch emotion.group {
        case .sun: return "\(lead) 나도 잎을 활짝 펴 볼게."
        case .leaf: return "\(lead) 나도 가만히 숨 쉬고 있을게."
        case .soil: return "\(lead) 나도 잎을 내려놓고 같이 쉴게."
        case .rain: return "\(lead) 같이 천천히 숨 쉬어 볼까?"
        }
    }

    // MARK: 누르면
    /// 누르기 반응마다 하는 짧은 말 (그때그때 하나를 골라요)
    static func tap(_ kind: PlantArtView.Reaction.Kind) -> String {
        let lines: [String] = switch kind {
        case .giggle: ["히히, 간지러워!", "헤헤, 반가워!", "키득키득"]
        case .surprise: ["앗, 깜짝이야!", "어? 나 불렀어?", "오!"]
        case .wink: ["나 여기 잘 있어!", "와 줘서 좋다", "찡긋!"]
        case .shy: ["헤헤, 부끄러워…", "그렇게 보면 쑥스러워", "고마워…"]
        case .hum: ["흠흠~ 햇빛 좋다", "랄랄라~", "바람이 살랑살랑~"]
        case .pet: ["잎이 살랑살랑", "기분 좋다~", "포근해"]
        case .tickle: ["하하, 그만그만!", "간질간질해!"]
        case .dizzy: ["어, 어질어질…", "빙글빙글~"]
        case .drink: ["아~ 시원해"]
        case .cheer: ["야호!"]
        case .nod: ["응."]
        }
        return lines.randomElement() ?? ""
    }

    /// 꾹 누르고 있을 때
    static let held = ["포근하다…", "조금만 더…", "따뜻해…"]
}
