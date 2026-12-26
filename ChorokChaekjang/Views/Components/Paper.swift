import SwiftUI

/// 종이 위의 가는 줄. 상자로 묶는 대신 줄 하나로 나눠요.
struct Rule: View {
    var color: Color = Palette.line
    var body: some View {
        Rectangle().fill(color).frame(height: 1)
    }
}

/// 작은 머리말
struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(Typo.label)
            .foregroundStyle(Palette.textTertiary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 화면의 질문 한 줄
struct Question: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(Typo.display)
            .tracking(Tracking.display)
            .foregroundStyle(Palette.text)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 편지지 한 장. 앱에서 종이 위에 따로 얹는 면은 이것 하나예요.
struct LetterSheet<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 24)
            .background(
                Rectangle()
                    .fill(Palette.paper)
                    .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
            )
    }
}

// MARK: - 입력칸
/// 공책에 쓰듯, 상자 없이 밑줄 하나만 있는 입력칸
struct InputFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.vertical, 12)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Palette.textTertiary).frame(height: 1)
            }
    }
}

extension View {
    func inputField() -> some View { modifier(InputFieldStyle()) }
}

/// 입력칸 안내 문구 — 시스템 기본 회색은 종이 위에서 흐려서, 흐린 글씨 색(대비 4.5:1 이상)으로 보여 줘요.
func fieldPrompt(_ text: String) -> Text {
    Text(text).foregroundStyle(Palette.textTertiary)
}

/// 위기 표현이 보였을 때 — 분석도 판단도 없이, 이야기할 수 있는 곳만 조용히 알려요.
struct CareNote: View {
    var action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("지금 많이 힘들다면, 바로 이야기할 수 있는 곳이 있어요.")
                .font(Typo.body)
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            Button("도움받을 곳 보기", action: action)
                .buttonStyle(QuietButtonStyle(color: Palette.accent))
                .padding(.leading, -8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
