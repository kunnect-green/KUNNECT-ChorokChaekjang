import SwiftUI

/// 편지 쓰기 — 백지 대신 시작 문장 셋 중 하나를 고르고, 한 문단을 이어 써요. 한 문장만 써도 맡길 수 있어요.
struct LetterComposer: View {
    /// 첫 편지(프로그램 마지막 날)인지
    let first: Bool
    @Binding var starter: String
    @Binding var text: String
    @FocusState private var writing: Bool

    private var starters: [String] { Copy.starters(first: first) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 0) {
                SectionLabel("어떤 말로 시작할까요?")
                    .padding(.bottom, 6)
                ForEach(starters, id: \.self) { line in
                    Button {
                        starter = line
                        writing = true
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Image(systemName: starter == line ? "checkmark" : "circle")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(starter == line ? Palette.brand : Palette.textTertiary)
                                .frame(width: 16)
                            Text(line)
                                .font(.callout.weight(starter == line ? .semibold : .regular))
                                .foregroundStyle(Palette.text)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle(scale: 0.98))
                    .accessibilityAddTraits(starter == line ? .isSelected : [])
                    Rule()
                }
            }

            LetterSheet {
                if !starter.isEmpty {
                    Text(starter)
                        .font(Typo.letter.weight(.semibold))
                        .foregroundStyle(Palette.text)
                }
                TextField("", text: $text, prompt: fieldPrompt("여기에 이어서 써 주세요. 한 문장이어도 괜찮아요."), axis: .vertical)
                    .font(Typo.letter)
                    .foregroundStyle(Palette.text)
                    .lineSpacing(7)
                    .lineLimit(5...14)
                    .focused($writing)
                    .accessibilityLabel("편지 본문")
            }
        }
    }
}
