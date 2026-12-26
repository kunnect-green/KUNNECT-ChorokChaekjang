import SwiftUI
import SwiftData

/// 도착한 편지 한 통
/// 4주 전 내가 쓴 문단 → 첫날과 요즘 사진 → 그동안 고른 마음의 색 흐름 → 치료사의 한 마디
/// 다육식물은 변화가 적어서, 편지의 중심은 사진 비교보다 감정 색 흐름에 둬요.
struct LetterReading: View {
    let plant: Plant
    let letter: Letter
    /// 날짜순으로 정렬된 모든 칸
    let entries: [Entry]

    /// 이 편지를 맡겨 둔 동안의 칸 (읽은 뒤의 칸은 넣지 않아요)
    private var period: [Entry] {
        let end = letter.openedAt ?? AppClock.now
        return entries.filter { $0.date >= letter.writtenAt.addingTimeInterval(-60) && $0.date <= end }
    }

    private var firstPhoto: Entry? { period.first { $0.photoData != nil } }
    private var latestPhoto: Entry? {
        guard let last = period.last(where: { $0.photoData != nil }), last.persistentModelID != firstPhoto?.persistentModelID
        else { return nil }
        return last
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("\(DateText.full(letter.writtenAt))의 내가")
                LetterSheet {
                    Text(letter.fullText)
                        .font(Typo.letter)
                        .foregroundStyle(Palette.text)
                        .lineSpacing(8)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("— \(Josa.attach(plant.name, "이", "가")) 맡아 둔 편지")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }

            if let firstPhoto {
                VStack(alignment: .leading, spacing: 14) {
                    SectionLabel(latestPhoto == nil ? "그날의 \(plant.name)" : "그날과 요즘")
                    HStack(alignment: .top, spacing: 16) {
                        photo(firstPhoto, caption: "첫날", tilt: -2)
                        if let latestPhoto {
                            photo(latestPhoto, caption: "가장 최근", tilt: 1.5)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }

            if !period.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionLabel("그동안 고른 마음")
                    HStack(alignment: .top, spacing: 3) {
                        ForEach(period) { entry in
                            VStack(spacing: 6) {
                                Rectangle()
                                    .fill(entry.emotion.group.ink)
                                    .frame(height: 46)
                                Text(entry.emotion.label)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Palette.text)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                Text(DateText.monthDay(entry.date))
                                    .font(.caption2)
                                    .foregroundStyle(Palette.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(DateText.monthDay(entry.date)), \(entry.emotion.label), \(entry.emotion.group.label)")
                        }
                    }
                    Text("햇빛·잎·흙·비. 어느 색이든 \(plant.name)에게 필요한 날씨였어요.")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let organization = plant.organization,
               let message = organization.therapistMessage(letterNumber: letter.number) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("\(organization.name) 치료사의 한 마디")
                    Text(message)
                        .font(Typo.body)
                        .foregroundStyle(Palette.text)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 14)
                        .overlay(alignment: .leading) {
                            Rectangle().fill(Palette.brand).frame(width: 2)
                        }
                }
            }
        }
    }

    private func photo(_ entry: Entry, caption: String, tilt: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PhotoPrint(data: entry.photoData, id: entry.persistentModelID, width: 150, tilt: tilt, border: 5)
            Text("\(caption) · \(DateText.monthDay(entry.date))")
                .font(Typo.caption)
                .foregroundStyle(Palette.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(caption) 사진, \(DateText.monthDay(entry.date))")
    }
}
