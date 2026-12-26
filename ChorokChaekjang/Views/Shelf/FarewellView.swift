import SwiftUI
import SwiftData

/// 식물이 떠났을 때 받는 '식물의 마지막 편지'. 지금까지의 사진을 모아 보여 주고, 책장은 그대로 남아요.
struct FarewellView: View {
    let plant: Plant
    let letter: Letter

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Entry.date) private var entries: [Entry]

    private var photos: [Entry] { entries.filter { $0.photoData != nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Question("\(plant.name)의 마지막 편지")

                    if !photos.isEmpty {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 14) {
                            ForEach(Array(photos.enumerated()), id: \.element.persistentModelID) { index, entry in
                                GeometryReader { geo in
                                    PhotoPrint(data: entry.photoData, id: entry.persistentModelID, width: geo.size.width,
                                               tilt: [-2, 1.5, -1, 2][index % 4], border: 4)
                                }
                                .aspectRatio(PhotoPrint.aspect, contentMode: .fit)
                            }
                        }
                    }

                    LetterSheet {
                        Text(letter.body)
                            .font(Typo.letter)
                            .foregroundStyle(Palette.text)
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("— \(plant.name)")
                            .font(Typo.caption)
                            .foregroundStyle(Palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 36)
            }
            .background(PaperBackground())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }

    /// 마지막 편지의 글. 몇 번 들여다봤는지와 가장 자주 고른 색을 담아요.
    static func text(plantName: String, entries: [Entry]) -> String {
        let count = entries.count
        var counts: [EmotionGroup: Int] = [:]
        for entry in entries { counts[entry.emotion.group, default: 0] += 1 }
        let top = EmotionGroup.allCases.max { (counts[$0] ?? 0) < (counts[$1] ?? 0) }
        var lines = ["그동안 \(count)번, 내 앞에 서서 들여다봐 줘서 고마웠어요."]
        if let top, count > 0 {
            lines.append("\(top.label) 같은 날이 가장 많았지만, 다른 날씨의 날에도 당신은 왔어요.")
        }
        lines.append("나는 떠나지만 책장은 그대로 있어요. 생각나면 펼쳐 봐요.")
        lines.append("다음에 만날 초록에게도, 지금처럼 가끔 들러 주세요.")
        return lines.joined(separator: "\n\n")
    }
}
