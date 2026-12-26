import Foundation
import SwiftData

/// 한 칸 = 한 번의 들여다보기 (식물 상태 + 오늘 해 준 돌봄 + 내 마음)
@Model
final class Entry {
    var date: Date = Date.now
    /// 식물 사진 (기기 안에만 저장. 데이터베이스 옆 폴더에 파일로 놓여요)
    @Attribute(.externalStorage) var photoData: Data?
    /// 고른 감정 카드
    var emotionRaw: String = Emotion.calm.rawValue
    /// "식물은 어떤 기분일 것 같아요?"에 고른 답 (건너뛰었으면 비어 있어요)
    var plantMoodID: String = ""
    /// 한 줄 (선택)
    var line: String = ""
    /// 한 줄을 쓸 때 보여 준 질문 카드
    var questionID: String = ""
    var questionText: String = ""
    /// 소속 권과 그 권에서 몇 번째 칸인지 (1부터)
    var bookNumber: Int = 1
    var slot: Int = 1
    /// 오늘 해 준 돌봄 ("water,soil") — `PlantCare`. 옛 기록은 비어 있어요.
    var careRaw: String = ""
    /// 첫날 / 들여다보기 / 편지 답장
    var kindRaw: String = Kind.weekly.rawValue

    enum Kind: String {
        case first, weekly, reply
    }

    init(date: Date, photoData: Data?, emotion: Emotion, plantMoodID: String, line: String,
         questionID: String, questionText: String, bookNumber: Int, slot: Int, kind: Kind) {
        self.date = date
        self.photoData = photoData
        self.emotionRaw = emotion.rawValue
        self.plantMoodID = plantMoodID
        self.line = line
        self.questionID = questionID
        self.questionText = questionText
        self.bookNumber = bookNumber
        self.slot = slot
        self.kindRaw = kind.rawValue
    }

    var emotion: Emotion { Emotion(rawValue: emotionRaw) ?? .calm }
    var plantMood: PlantMood? { PlantMood.find(plantMoodID) }
    var kind: Kind { Kind(rawValue: kindRaw) ?? .weekly }
    var care: [PlantCare] { PlantCare.parse(careRaw) }
}
