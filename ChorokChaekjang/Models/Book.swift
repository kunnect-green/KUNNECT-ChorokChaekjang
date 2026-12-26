import Foundation
import SwiftData

/// 4칸 = 한 권
@Model
final class Book {
    var number: Int = 1
    /// 직접 고친 제목 (비어 있으면 "몰랑이와 보낸 11월"처럼 자동으로 붙여요)
    var customTitle: String = ""
    var startedAt: Date = Date.now
    /// 4칸이 찼거나 편지가 도착해 권이 닫힌 날
    var completedAt: Date?

    init(number: Int, startedAt: Date) {
        self.number = number
        self.startedAt = startedAt
    }

    var isOpen: Bool { completedAt == nil }

    func title(plantName: String) -> String {
        let custom = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        let month = Cycle.calendar.component(.month, from: startedAt)
        return "\(Josa.attach(plantName, "과", "와")) 보낸 \(month)월"
    }
}
