import SwiftUI
import SwiftData

/// 들여다보기 — 식물 기록과 마음돌봄을 한 버튼·한 흐름으로 (specs/007). 1분이면 끝나요.
/// ① 식물 사진 → ② 식물의 상태 + 오늘 해 준 돌봄 → ③ "그럼 나는요?" 감정 카드 → ④ 한 줄(선택)
/// → 한 칸 완료 + 식물의 답(식물 상태와 내 마음을 이어서 비춤) + 마음에 맞춘 1분 돌봄 제안(선택)
/// 주 단위 제한이 없어요. 물을 줄 때, 마음이 소란할 때, 생각날 때 언제든 한 칸.
struct LookInFlow: View {
    let plant: Plant

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Step: Int { case photo, plantMood, emotion, line, done }

    @State private var step: Step = .photo
    @State private var forward = true
    @State private var photo: Data?
    @State private var plantMoodID = ""
    @State private var care: [PlantCare] = []
    /// 방금 고른 돌봄 — 식물이 말풍선으로 고마워해요.
    @State private var lastCare: PlantCare?
    /// 완료 화면에서 고른 1분 돌봄
    @State private var careSession: CareActivity?
    @State private var emotion: Emotion?
    @State private var line = ""
    @State private var shelved: Librarian.Shelved?
    @State private var showHelp = false
    @State private var isSaving = false
    /// 열 때 한 번 정하고, 저장한 뒤에 다시 그려져도 바뀌지 않아요.
    @State private var ghost: Data?
    @State private var question: QuestionCard
    @State private var weekIndex: Int
    /// 마음을 고를 때 식물이 "응" 하고 끄덕이는 신호
    @State private var nodCue: PlantCue?

    init(plant: Plant, ghost: Data?, weekIndex: Int) {
        self.plant = plant
        _ghost = State(initialValue: ghost)
        _weekIndex = State(initialValue: weekIndex)
        _question = State(initialValue: QuestionCard.forWeek(index: weekIndex, organization: plant.organization))
    }

    private var questionText: String { question.resolved(plantName: plant.name) }

    var body: some View {
        ZStack {
            switch step {
            case .photo: photoStep
            case .plantMood: plantMoodStep
            case .emotion: emotionStep
            case .line: lineStep
            case .done: doneStep
            }
        }
        .transition(.step(forward: forward, reduceMotion: reduceMotion))
        .id(step)
        .animation(Motion.fluid(reduceMotion), value: step)
        // 위쪽 흙길 — 한 단계를 마칠 때마다 식물이 씨를 뿌리고 다음 자리로 폴짝 뛰어가요.
        .stepTrail(step == .done ? nil : step.rawValue + 1, total: 4)
        .animation(.easeInOut(duration: 0.25), value: step == .done)
        .sheet(isPresented: $showHelp) { HelpView(urgent: true) }
        .fullScreenCover(item: $careSession) { CareSessionView(activity: $0) }
        .interactiveDismissDisabled(step != .photo && step != .done)
    }

    private func go(to next: Step) {
        forward = next.rawValue > step.rawValue
        Task { @MainActor in
            withAnimation(Motion.fluid(reduceMotion)) { step = next }
        }
    }

    // MARK: S06 촬영
    private var photoStep: some View {
        StepScaffold(onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: 18) {
                Question(ghost == nil ? Copy.cameraHintFirst : Copy.cameraHint)
                PhotoCapture(photo: $photo, ghost: ghost, demoIndex: weekIndex)
            }
        } footer: {
            Button("다음") { go(to: .plantMood) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(photo == nil)
            if photo == nil {
                Button("사진 없이 넘어가기") { go(to: .plantMood) }
                    .buttonStyle(QuietButtonStyle())
            }
        }
    }

    // MARK: S07 식물 살피기 — 상태 + 오늘 해 준 돌봄
    private var plantMoodStep: some View {
        StepScaffold(onBack: { go(to: .photo) }, onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: 18) {
                // 듀오링고처럼 캐릭터가 말풍선으로 묻고, 고르면 그 답을 받아 줘요. (판정 없이 따라 비추기만)
                TalkingPlant(line: lastCare?.thanks
                                 ?? (plantMoodID.isEmpty ? PlantTalk.askPlantMood : PlantTalk.plantMoodReply(plantMoodID)),
                             stage: 2, size: 96, bubble: .trailing,
                             mood: PlantMood.find(plantMoodID)?.group.plantMood, cue: nodCue)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Copy.plantFeeling(plant.name))
                    .accessibilityAddTraits(.isHeader)
                // 식물 상태 8개를 두 줄 칩으로 — 아래의 '오늘 해 준 것'까지 한 화면에 들어오게 해요.
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(PlantMood.all) { mood in
                        let on = plantMoodID == mood.id
                        Button {
                            plantMoodID = on ? "" : mood.id
                            lastCare = nil
                        } label: {
                            HStack(alignment: .center, spacing: 8) {
                                Circle().fill(mood.group.ink).frame(width: 8, height: 8)
                                Text(mood.text)
                                    .font(.footnote.weight(on ? .semibold : .regular))
                                    .foregroundStyle(Palette.text)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.85)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .chunky(RoundedRectangle(cornerRadius: 12, style: .continuous),
                                    face: on ? mood.group.wash : Palette.surface,
                                    edge: on ? mood.group.ink : Palette.line, depth: 3,
                                    stroke: on ? mood.group.ink : Palette.line)
                        }
                        .buttonStyle(PressableStyle(scale: 0.96))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .sensoryFeedback(.selection, trigger: plantMoodID)
                .onChange(of: plantMoodID) { _, new in
                    if !new.isEmpty { nodCue = PlantCue(kind: .nod) }
                }

                careChips
                    .padding(.top, 6)
            }
        } footer: {
            Button("다음") { go(to: .emotion) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(plantMoodID.isEmpty && care.isEmpty)
            Button("잘 모르겠어요, 바로 내 마음으로") {
                plantMoodID = ""
                go(to: .emotion)
            }
            .buttonStyle(QuietButtonStyle())
        }
    }

    /// 오늘 해 준 돌봄 — 여러 개 고를 수 있고, 비워 둬도 돼요.
    private var careChips: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("오늘 \(plant.name)에게 해 준 것")
                    .font(Typo.headline)
                    .foregroundStyle(Palette.text)
                Text("선택 · 여러 개")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textTertiary)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(PlantCare.allCases) { item in
                    let on = care.contains(item)
                    Button {
                        if on { care.removeAll { $0 == item } } else { care.append(item) }
                        lastCare = on ? nil : item
                        if !on { nodCue = PlantCue(kind: item == .water ? .drink : .nod) }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: item.symbol)
                                .font(.footnote.weight(.semibold))
                            Text(item.label)
                                .font(.footnote.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .foregroundStyle(on ? Palette.onPrimary : Palette.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 6)
                        .chunky(RoundedRectangle(cornerRadius: 12, style: .continuous),
                                face: on ? Palette.primary : Palette.surfaceSunken,
                                edge: on ? Palette.primaryEdge : Palette.line, depth: 3)
                    }
                    .buttonStyle(PressableStyle(scale: 0.95))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .sensoryFeedback(.selection, trigger: care)
        }
    }

    // MARK: S07 마음 고르기 — 나
    private var emotionStep: some View {
        StepScaffold(onBack: { go(to: .plantMood) }, onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: 18) {
                // 고른 마음의 색 그룹을 따라 식물이 표정을 바꾸고, 한 문장으로 받아 줘요.
                // 햇빛 → 환하게 · 잎 → 편안하게 · 흙 → 함께 쉬듯 · 비 → 천천히 숨 고르기
                TalkingPlant(line: emotion.map { PlantTalk.mirror($0, day: true) } ?? PlantTalk.askMyMood,
                             stage: 2, size: 96, bubble: .trailing,
                             mood: emotion?.group.plantMood, cue: nodCue)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Copy.andMe)
                    .accessibilityAddTraits(.isHeader)
                EmotionPicker(selection: $emotion)
                    .onChange(of: emotion) { _, new in
                        if new != nil { nodCue = PlantCue(kind: .nod) }
                    }
            }
        } footer: {
            Button("다음") { go(to: .line) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(emotion == nil)
        }
    }

    // MARK: S08 한 줄
    private var lineStep: some View {
        StepScaffold(onBack: { go(to: .emotion) }, onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: 20) {
                Question(Copy.lineTitle)
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("오늘의 질문")
                    Text(questionText)
                        .font(Typo.body)
                        .foregroundStyle(Palette.text)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                TextField("", text: $line, prompt: fieldPrompt("한 줄이면 충분해요"), axis: .vertical)
                    .font(Typo.letter)
                    .foregroundStyle(Palette.text)
                    .lineLimit(1...6)
                    .inputField()
                    .accessibilityLabel("한 줄")
                Text("비워 두어도 한 칸은 채워져요.")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
            }
        } footer: {
            Button("책장에 꽂기") { save() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isSaving)
        }
    }

    // MARK: S09 한 칸 완료 — 식물의 답과 1분 돌봄 제안
    private var doneStep: some View {
        StepScaffold {
            if let shelved {
                ShelvedView(plant: plant, shelved: shelved)
                replyCard(shelved.entry)
                    .padding(.top, 22)
                if CareCheck.needsCare(shelved.entry.line) {
                    Rule().padding(.vertical, 20)
                    CareNote { showHelp = true }
                } else {
                    careSuggestion(for: shelved.entry.emotion)
                        .padding(.top, 14)
                }
            }
        } footer: {
            Button("닫기") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    /// 식물의 답 — 식물의 상태(또는 해 준 돌봄)와 내 마음을 한 문장씩 이어서 비춰요.
    private func replyCard(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("\(Josa.attach(plant.name, "이", "가")) 하는 말")
            Text(PlantTalk.reply(plantMoodID: entry.plantMoodID, care: entry.care, emotion: entry.emotion))
                .font(Typo.letter)
                .foregroundStyle(Palette.text)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.paper, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// 고른 마음의 색에 맞춘 1분 돌봄 하나 — 해도 되고 안 해도 돼요.
    private func careSuggestion(for emotion: Emotion) -> some View {
        let activity = CareActivity.suggested(for: emotion.group)
        return Button { careSession = activity } label: {
            HStack(spacing: 14) {
                Image(systemName: activity.symbol)
                    .font(.title3)
                    .foregroundStyle(activity.group.ink)
                    .frame(width: 48, height: 48)
                    .background(activity.group.wash, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(Copy.careSuggestTitle)
                        .font(Typo.label)
                        .foregroundStyle(Palette.textSecondary)
                    Text(activity.title)
                        .font(Typo.headline)
                        .foregroundStyle(Palette.text)
                    Text("\(activity.durationLabel) · 하고 싶을 때만")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.textTertiary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
            .padding(14)
            .chunky(RoundedRectangle(cornerRadius: 16, style: .continuous),
                    face: Palette.surface, edge: Palette.line, depth: 3, stroke: Palette.line)
        }
        .buttonStyle(PressableStyle(scale: 0.97))
        .accessibilityLabel("\(Copy.careSuggestTitle) \(activity.title), \(activity.durationLabel)")
    }

    private func save() {
        guard !isSaving, let emotion else { return }
        isSaving = true
        let written = !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        shelved = Librarian.shelve(context: context, photo: photo, emotion: emotion, plantMoodID: plantMoodID,
                                   care: care, line: line, question: written ? question : nil,
                                   questionText: written ? questionText : "", kind: .weekly, now: AppClock.now)
        go(to: .done)
        Task { await AppSync.refresh(context: context) }
    }
}
