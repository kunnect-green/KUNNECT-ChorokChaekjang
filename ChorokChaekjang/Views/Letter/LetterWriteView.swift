import SwiftUI
import SwiftData

/// 다음 편지 쓰기 → 봉인. 편지 답장 뒤나, 맡겨 둔 편지가 없을 때 홈에서 열려요.
struct LetterWriteView: View {
    let plant: Plant
    let first: Bool
    /// 이 편지와 함께 가는 권
    let bookNumber: Int
    var onDone: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var starter = ""
    @State private var text = ""
    @State private var sealed: Letter?
    @State private var showHelp = false

    var body: some View {
        ZStack {
            if let sealed {
                StepScaffold {
                    SealView(plantName: plant.name, arrivesAt: sealed.arrivesAt)
                        .padding(.top, 12)
                    if CareCheck.needsCare(sealed.body) {
                        Rule().padding(.vertical, 20)
                        CareNote { showHelp = true }
                    }
                } footer: {
                    Button("닫기", action: onDone)
                        .buttonStyle(PrimaryButtonStyle())
                }
                .transition(.step(forward: true, reduceMotion: reduceMotion))
            } else {
                StepScaffold(onClose: onDone) {
                    VStack(alignment: .leading, spacing: 24) {
                        VStack(alignment: .leading, spacing: 8) {
                            Question("\(Cycle.letterSpan) 뒤의 나에게")
                            Text("\(Josa.attach(plant.name, "이", "가")) 맡아 두었다가 \(DateText.monthDay(Cycle.arrival(writtenAt: AppClock.now)))에 전해 줄 편지예요.")
                                .font(Typo.body)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        LetterComposer(first: first, starter: $starter, text: $text)
                    }
                } footer: {
                    Button("편지 맡기기") {
                        let letter = Librarian.seal(context: context, starter: starter, body: text,
                                                    bookNumber: bookNumber, now: AppClock.now)
                        withAnimation(Motion.fluid(reduceMotion)) { sealed = letter }
                        Task { await AppSync.refresh(context: context) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .sheet(isPresented: $showHelp) { HelpView(urgent: true) }
    }
}
