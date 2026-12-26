import Foundation
import SwiftData

/// 프로그램에서 데려온 식물 한 그루 (한 사람당 한 그루)
@Model
final class Plant {
    var name: String = ""
    /// 등록일 (프로그램 마지막 날)
    var createdAt: Date = Date.now
    /// 함께 있음 / 떠남
    var statusRaw: String = Status.together.rawValue
    var leftAt: Date?
    /// 기관 코드 — 옛 기록과 맞추려고 남겨 둔 칸이에요. 지금은 쓰지 않아요.
    var orgCode: String = ""

    /// 주 1회 알림
    var notifyOn: Bool = true
    /// 알림 요일 (Calendar 기준 1=일요일 … 7=토요일). 기본은 토요일 낮.
    var notifyWeekday: Int = 7
    var notifyHour: Int = 13
    var notifyMinute: Int = 0

    enum Status: String {
        case together, left
    }

    init(name: String, orgCode: String, createdAt: Date) {
        self.name = name
        self.orgCode = orgCode
        self.createdAt = createdAt
    }

    var status: Status {
        get { Status(rawValue: statusRaw) ?? .together }
        set { statusRaw = newValue.rawValue }
    }

    var isTogether: Bool { status == .together }
    /// 개인 사용자 버전에서는 기관 연계를 쓰지 않아요(대표님 피드백 4, specs/007). 질문 카드는 기본 질문만,
    /// 편지에 치료사의 한 마디도 넣지 않아요. 연계를 다시 켤 때는 `Organization.find(code: orgCode)`로 되돌려요.
    var organization: Organization? { nil }
}
