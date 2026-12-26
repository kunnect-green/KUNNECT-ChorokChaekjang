import Foundation

/// 옛 버전(11/12)의 씨앗·꾸밈 대여 기록을 지우는 일만 남겨 뒀어요.
/// 대표님 피드백("반복 방문을 유도하기보다 찾을 이유를")에 따라 씨앗·씨앗 도서관·꾸밈 대여는 뺐어요. (specs/007)
enum Garden {
    private static let oldKeys = ["garden.owned", "garden.loans", "garden.careSeeds", "garden.careLog"]

    /// 기록을 모두 지우거나 예시를 새로 불러올 때 옛 씨앗·꾸밈 기록도 비워요.
    static func reset() {
        for key in oldKeys { UserDefaults.standard.removeObject(forKey: key) }
    }
}
