import SwiftUI
import SwiftData

/// 편지 도착 → 읽기 → 답장(지금 사진 + 감정 카드) → 다음 편지
struct LetterFlow: View {
    let plant: Plant
    let letter: Letter

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Entry.date) private var entries: [Entry]

    private enum Step: Int { case envelope, reading, reply, ask, write }

    @State private var step: Step
    @State private var forward = true
    @State private var flap: CGFloat = 0
    @State private var photo: Data?
    @State private var emotion: Emotion?
    @State private var replyBook = 1
    @State private var isSaving = false

    init(plant: Plant, letter: Letter) {
        self.plant = plant
        self.letter = letter
        // 이미 열어 본 편지는 바로 읽는 화면에서 시작해요.
        _step = State(initialValue: letter.openedAt == nil ? .envelope : .reading)
    }

    private var now: Date { AppClock.now }
    /// 오늘 이미 들여다봤다면 그 칸이 답장이 돼요.
    private var todayEntry: Entry? {
        entries.last { Cycle.calendar.isDate($0.date, inSameDayAs: now) }
    }

    var body: some View {
        ZStack {
            switch step {
            case .envelope: envelopeStep
            case .reading: readingStep
            case .reply: replyStep
            case .ask: askStep
            case .write:
                LetterWriteView(plant: plant, first: false, bookNumber: replyBook) { dismiss() }
            }
        }
        .transition(.step(forward: forward, reduceMotion: reduceMotion))
        .id(step)
        .animation(Motion.fluid(reduceMotion), value: step)
    }

    private func go(to next: Step) {
        forward = next.rawValue > step.rawValue
        Task { @MainActor in
            withAnimation(Motion.fluid(reduceMotion)) { step = next }
        }
    }

    // MARK: S12 봉투
    private var envelopeStep: some View {
        StepScaffold(onClose: { dismiss() }) {
            VStack(spacing: 26) {
                Question(Copy.letterArrived(plant.name))
                ZStack(alignment: .bottom) {
                    PlantArtView(stage: 3, water: .fine, sway: true)
                        .frame(width: 190, height: 190)
                        .offset(x: -70)
                    Envelope(open: flap)
                        .frame(width: 170)
                        .rotationEffect(.degrees(4))
                        .offset(x: 62, y: -8)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
                Text("\(DateText.full(letter.writtenAt))의 내가 쓴 편지예요.")
                    .font(Typo.body)
                    .foregroundStyle(Palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } footer: {
            Button("편지 열기") {
                Librarian.open(letter, context: context, now: now)
                Task {
                    if !reduceMotion {
                        withAnimation(.easeInOut(duration: 0.6)) { flap = 1 }
                        try? await Task.sleep(for: .milliseconds(650))
                    }
                    go(to: .reading)
                    await AppSync.refresh(context: context)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    // MARK: S12 편지 읽기
    private var readingStep: some View {
        StepScaffold(onClose: { dismiss() }) {
            LetterReading(plant: plant, letter: letter, entries: entries)
        } footer: {
            if plant.isTogether {
                Button("답장하기") { go(to: .reply) }
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Button("닫기") {
                    Librarian.close(letter, replied: false, context: context, now: now)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    // MARK: S13 답장
    private var replyStep: some View {
        StepScaffold(onBack: { go(to: .reading) }, onClose: { dismiss() }) {
            if let todayEntry {
                VStack(alignment: .leading, spacing: 20) {
                    Question("오늘 들여다본 \(plant.name)의 모습을\n답장에 담을게요")
                    HStack(alignment: .bottom, spacing: 18) {
                        PhotoPrint(data: todayEntry.photoData, id: todayEntry.persistentModelID, width: 208,
                                   fallback: todayEntry.emotion.group.wash, tilt: -2)
                        EmotionTag(emotion: todayEntry.emotion).padding(.bottom, 10)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 22) {
                    Question("지금 \(plant.name)의 모습으로\n답장해 볼까요?")
                    PhotoCapture(photo: $photo, ghost: entries.last { $0.photoData != nil }?.photoData,
                                 demoIndex: entries.count, maxHeight: 300)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("지금의 마음도 한 장 골라 주세요")
                            .font(Typo.headline)
                            .foregroundStyle(Palette.text)
                        EmotionPicker(selection: $emotion)
                    }
                }
            }
        } footer: {
            Button("답장 보내기") { sendReply() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isSaving || (todayEntry == nil && emotion == nil))
            Button("답장 없이 닫기") {
                Librarian.close(letter, replied: false, context: context, now: now)
                Task { await AppSync.refresh(context: context) }
                dismiss()
            }
            .buttonStyle(QuietButtonStyle(color: Palette.textSecondary))
        }
    }

    private func sendReply() {
        guard !isSaving else { return }
        isSaving = true
        if let todayEntry {
            replyBook = todayEntry.bookNumber
        } else if let emotion {
            let shelved = Librarian.shelve(context: context, photo: photo, emotion: emotion, kind: .reply, now: now)
            replyBook = shelved.book.number
        }
        Librarian.close(letter, replied: true, context: context, now: now)
        Task { await AppSync.refresh(context: context) }
        // 8주 편지부터는 이어 갈지 먼저 물어요.
        go(to: letter.number >= 2 ? .ask : .write)
    }

    // MARK: S13 다음 편지도 맡길까요?
    private var askStep: some View {
        StepScaffold {
            VStack(alignment: .leading, spacing: 16) {
                Envelope()
                    .frame(width: 150)
                    .rotationEffect(.degrees(-4))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
                Question("다음 편지도 맡길까요?")
                Text("맡기면 \(Cycle.letterSpan) 뒤에 \(Josa.attach(plant.name, "이", "가")) 다시 가져와요. 쉬어도 책장은 그대로 있고, 편지는 언제든 다시 맡길 수 있어요.")
                    .font(Typo.body)
                    .foregroundStyle(Palette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            Button("맡길게요") { go(to: .write) }
                .buttonStyle(PrimaryButtonStyle())
            Button("이번엔 쉴게요") { dismiss() }
                .buttonStyle(QuietButtonStyle())
        }
    }
}
