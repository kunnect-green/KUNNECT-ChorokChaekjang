import SwiftUI

/// 한 단계씩 넘어가는 흐름(온보딩, 들여다보기, 편지)의 틀
/// 위에는 뒤로·닫기, 가운데는 내용, 아래에는 버튼이 놓여요.
struct StepScaffold<Content: View, Footer: View>: View {
    var onBack: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    /// 자판이 올라와 있는 동안에는 아래 버튼을 접고 '완료'만 남겨서, 쓰고 있는 칸이 가려지지 않게 해요.
    @State private var keyboardUp = false

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 28)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Group {
                if keyboardUp {
                    HStack {
                        Spacer()
                        Button("완료") {
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                                            to: nil, from: nil, for: nil)
                        }
                        .buttonStyle(QuietButtonStyle())
                    }
                    .padding(.horizontal, 16)
                } else {
                    VStack(spacing: 2) { footer }
                        .padding(.horizontal, 24)
                        .padding(.top, 12)
                        .padding(.bottom, 8)
                        .frame(maxWidth: 560)
                }
            }
            .frame(maxWidth: .infinity)
            .background(PaperBackground())
            .overlay(alignment: .top) { Rule() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardUp = false
        }
        .background(PaperBackground())
    }

    private var topBar: some View {
        HStack {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("이전")
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
            // 단계 표시(StepTrail)는 흐름 전체에 하나만 두고 이 자리 위에 얹어요.
            // 화면이 옆으로 넘어갈 때 함께 미끄러지지 않고, 식물이 제자리에서 다음 칸으로 뛰어 건너가게요.
            Spacer()
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("닫기")
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .foregroundStyle(Palette.textSecondary)
        .padding(.horizontal, 10)
        .background(PaperBackground())
    }
}
