import Foundation
import SwiftData

/// 식물이 맡아 두었다가 전해 주는 편지
@Model
final class Letter {
    /// 몇 번째 편지인지 (1부터)
    var number: Int = 1
    /// 고른 시작 문장
    var starter: String = ""
    var body: String = ""
    var writtenAt: Date = Date.now
    /// 도착일 = 작성일 + 28일. 날짜 기준이라 들여다보기를 쉬어도 편지는 와요.
    var arrivesAt: Date = Date.now
    /// 처음 열어 본 때
    var openedAt: Date?
    /// 답장을 마쳤거나, 답장 없이 닫은 때
    var closedAt: Date?
    /// 사진과 감정 카드로 답장했는지
    var hasReply: Bool = false
    /// 이 편지를 쓴 날의 칸이 꽂힌 권
    var bookNumber: Int = 1
    /// 식물이 떠날 때 받는 마지막 편지
    var isFarewell: Bool = false

    init(number: Int, starter: String, body: String, writtenAt: Date, arrivesAt: Date, bookNumber: Int) {
        self.number = number
        self.starter = starter
        self.body = body
        self.writtenAt = writtenAt
        self.arrivesAt = arrivesAt
        self.bookNumber = bookNumber
    }

    func hasArrived(now: Date) -> Bool { arrivesAt <= now }

    /// 시작 문장과 본문을 이어 붙인 글
    var fullText: String {
        let lead = starter.trimmingCharacters(in: .whitespacesAndNewlines)
        let rest = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if lead.isEmpty { return rest }
        if rest.isEmpty { return lead }
        return lead.replacingOccurrences(of: "…", with: "") + " " + rest
    }
}
