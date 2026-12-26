import Foundation

/// 기관 코드별 워크북 질문과 치료사의 한 마디 — 개인 사용자 버전(specs/007)에서는 쓰지 않고 v2를 위해 남겨 뒀어요.
/// 기본 질문(`QuestionCard.defaults`)만 들여다보기의 한 줄 질문으로 써요.
/// 프로토타입에서는 앱 안의 JSON(Organizations.json)에 미리 넣어 둬요. 정식 버전에서는 서버로 옮겨요.
struct Organization: Codable, Identifiable, Hashable {
    let code: String
    let name: String
    /// 기수 이름
    let cohort: String
    let questions: [QuestionCard]
    /// 편지에 담기는 치료사의 한 마디 (첫 번째는 4주 편지, 두 번째는 8주 편지)
    let therapistMessages: [String]

    var id: String { code }

    func therapistMessage(letterNumber: Int) -> String? {
        guard !therapistMessages.isEmpty else { return nil }
        return therapistMessages[min(max(letterNumber, 1), therapistMessages.count) - 1]
    }

    private static let all: [Organization] = {
        guard let url = Bundle.main.url(forResource: "Organizations", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Organization].self, from: data) else { return [] }
        return list
    }()

    /// 코드는 대소문자·띄어쓰기를 가리지 않아요.
    static func normalize(_ code: String) -> String {
        code.uppercased().filter { !$0.isWhitespace && $0 != "-" }
    }

    static func find(code: String) -> Organization? {
        let key = normalize(code)
        guard !key.isEmpty else { return nil }
        return all.first { normalize($0.code) == key }
    }

    /// 시연용으로 쓰는 첫 번째 기관
    static var demo: Organization? { all.first }
}

/// 한 줄을 쓸 때 보여 주는 질문 카드
struct QuestionCard: Codable, Identifiable, Hashable {
    let id: String
    /// {name}은 식물 이름으로, {이가}·{은는}·{을를}·{와과}는 이름에 맞는 조사로 바뀌어요.
    let text: String

    func resolved(plantName: String) -> String {
        text
            .replacingOccurrences(of: "{name}{이가}", with: Josa.attach(plantName, "이", "가"))
            .replacingOccurrences(of: "{name}{은는}", with: Josa.attach(plantName, "은", "는"))
            .replacingOccurrences(of: "{name}{을를}", with: Josa.attach(plantName, "을", "를"))
            .replacingOccurrences(of: "{name}{와과}", with: Josa.attach(plantName, "과", "와"))
            .replacingOccurrences(of: "{name}", with: plantName)
    }

    /// 기관 코드가 없을 때 쓰는 기본 질문. 식물을 주어로 한 질문으로만 써요.
    static let defaults: [QuestionCard] = [
        QuestionCard(id: "base-1", text: "{name}에게 요즘을 한 줄로 들려준다면요?"),
        QuestionCard(id: "base-2", text: "{name}{이가} 지금 내 옆에서 한마디 한다면 뭐라고 할까요?"),
        QuestionCard(id: "base-3", text: "{name}처럼 가만히 머문 순간이 요즘 있었나요?"),
        QuestionCard(id: "base-4", text: "{name}에게 고마운 것이 하나 있다면요?"),
        QuestionCard(id: "base-5", text: "{name}{이가} 자라는 속도로 산다면, 요즘 덜어 내고 싶은 일은요?"),
        QuestionCard(id: "base-6", text: "{name} 옆에 두고 싶은 요즘의 장면은요?")
    ]

    /// 주마다 하나씩 차례로 나와요.
    static func forWeek(index: Int, organization: Organization?) -> QuestionCard {
        let list = organization?.questions.isEmpty == false ? organization!.questions : defaults
        return list[max(index, 0) % list.count]
    }
}
