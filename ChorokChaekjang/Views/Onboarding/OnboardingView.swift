import SwiftUI
import SwiftData

/// 처음 한 번, 5분 안에 끝나는 시작 흐름
/// [초록책장에서 하는 일 한 장] → ① 식물 이름과 첫 사진 → ② 오늘의 마음(책 → 책갈피)
/// → ③ 편지(시작 문장 고르기 + 이어 쓰기를 한 화면에) → ④ 봉인 → (알림을 받으면) 요일·시간 고르기
/// 위쪽 흙길에서는 작은 식물이 단계를 마칠 때마다 씨를 뿌리고 다음 자리로 폴짝 뛰어가요.
struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Step: Int { case start, plant, mood, letter, seal, notify }

    @State private var step: Step = .start
    @State private var forward = true
    @State private var name = ""
    @State private var photo: Data?
    @State private var emotion: Emotion?
    @State private var starter = ""
    @State private var text = ""
    @State private var isFinishing = false
    @State private var plantCue: PlantCue?
    @State private var nodCue: PlantCue?
    /// 봉인 화면에 보여 줄 도착일 (화면이 다시 그려져도 바뀌지 않게 한 번만 정해요)
    @State private var arrivesAt = Cycle.arrival(writtenAt: AppClock.now)
    /// 주간 알림 요일(1 = 일요일 … 7 = 토요일)과 시간. 기본은 토요일 낮 1시.
    @State private var notifyWeekday = 7
    @State private var notifyTime = OnboardingView.time(hour: 13)

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 흙길 위 식물의 자리 (첫 소개 화면에서는 길을 감춰요)
    private var trailStep: Int? {
        switch step {
        case .start: nil
        case .plant: 1
        case .mood: 2
        case .letter: 3
        case .seal, .notify: 4
        }
    }

    var body: some View {
        ZStack {
            switch step {
            case .start: startStep
            case .plant: plantStep
            case .mood: moodStep
            case .letter: letterStep
            case .seal: sealStep
            case .notify: notifyStep
            }
        }
        .transition(.step(forward: forward, reduceMotion: reduceMotion))
        .id(step)
        .animation(Motion.fluid(reduceMotion), value: step)
        .stepTrail(trailStep, total: 4)
        .animation(.easeInOut(duration: 0.25), value: trailStep == nil)
    }

    private func go(to next: Step) {
        forward = next.rawValue > step.rawValue
        if forward, step == .start { plantCue = PlantCue(kind: .pet) }
        Task { @MainActor in
            withAnimation(Motion.fluid(reduceMotion)) { step = next }
        }
    }

    // MARK: 시작 — 초록책장에서 하는 일 (개인 사용자 버전: 기관 코드는 v2로 미뤘어요)
    private var startStep: some View {
        StepScaffold {
            VStack(alignment: .leading, spacing: 24) {
                // 듀오링고처럼 캐릭터가 먼저 말을 건네요. 눌러 보면 매번 다른 표정으로 반응해요.
                TalkingPlant(line: PlantTalk.hello, stage: 2, size: 150, bubble: .trailing, cue: plantCue)
                    .padding(.top, 8)

                Question(Copy.coreExperience)

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Copy.introPoints, id: \.title) { point in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: point.symbol)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Palette.brand)
                                .frame(width: 26)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(point.title)
                                    .font(Typo.headline)
                                    .foregroundStyle(Palette.text)
                                Text(point.detail)
                                    .font(Typo.caption)
                                    .foregroundStyle(Palette.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        } footer: {
            Button("함께 시작하기") { go(to: .plant) }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    // MARK: ① 식물 등록
    private var plantStep: some View {
        StepScaffold(onBack: { go(to: .start) }) {
            VStack(alignment: .leading, spacing: 22) {
                Question("이 식물을 뭐라고 부를까요?")
                TextField("", text: $name, prompt: fieldPrompt("예: 몰랑이"))
                    .font(Typo.title)
                    .submitLabel(.done)
                    .inputField()
                    .accessibilityLabel("식물 이름")
                    .onChange(of: name) { _, new in
                        if new.count > 12 { name = String(new.prefix(12)) }
                    }

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("첫 사진")
                    Text(Copy.cameraHintFirst)
                        .font(Typo.body)
                        .foregroundStyle(Palette.textSecondary)
                    PhotoCapture(photo: $photo, ghost: nil, demoIndex: 0, maxHeight: 300)
                        .padding(.top, 4)
                }
            }
        } footer: {
            Button("다음") { go(to: .mood) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(trimmedName.isEmpty || photo == nil)
            if photo == nil {
                Button("사진은 다음에 찍을게요") { go(to: .mood) }
                    .buttonStyle(QuietButtonStyle())
                    .disabled(trimmedName.isEmpty)
            }
        }
    }

    // MARK: ② 오늘의 마음 — 책 네 권 → 책갈피 네 장
    private var moodStep: some View {
        StepScaffold(onBack: { go(to: .plant) }) {
            VStack(alignment: .leading, spacing: 22) {
                TalkingPlant(line: emotion.map { PlantTalk.mirror($0, day: true) } ?? PlantTalk.askTodayMood,
                             stage: 2, size: 96, bubble: .trailing,
                             mood: emotion?.group.plantMood, cue: nodCue)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("오늘의 마음을 한 장 골라 주세요")
                    .accessibilityAddTraits(.isHeader)
                EmotionPicker(selection: $emotion)
                    .onChange(of: emotion) { _, new in
                        if new != nil { nodCue = PlantCue(kind: .nod) }
                    }
            }
        } footer: {
            Button("다음") { go(to: .letter) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(emotion == nil)
        }
    }

    // MARK: ③ 편지 — 시작 문장 고르기와 이어 쓰기를 한 화면에
    private var letterStep: some View {
        StepScaffold(onBack: { go(to: .mood) }) {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 8) {
                    Question("\(Cycle.letterSpan) 뒤의 나에게")
                    Text("\(Josa.attach(trimmedName, "이", "가")) 맡아 두었다가 \(DateText.monthDay(arrivesAt))에 전해 줄 편지예요.")
                        .font(Typo.body)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                LetterComposer(first: true, starter: $starter, text: $text)
            }
        } footer: {
            Button("편지 맡기기") {
                arrivesAt = Cycle.arrival(writtenAt: AppClock.now)
                go(to: .seal)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    // MARK: ④ 봉인
    private var sealStep: some View {
        StepScaffold {
            SealView(plantName: trimmedName, arrivesAt: arrivesAt)
                .padding(.top, 12)
        } footer: {
            Button("알림 받고 시작하기") { go(to: .notify) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isFinishing)
            Button("알림 없이 시작하기") { start(withNotifications: false) }
                .buttonStyle(QuietButtonStyle())
                .disabled(isFinishing)
            Text("알림을 받으면 원하는 요일과 시간을 고를 수 있어요.")
                .font(Typo.caption)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.bottom, 4)
        }
    }

    // MARK: 알림 시간 고르기
    private var notifyStep: some View {
        StepScaffold(onBack: { go(to: .seal) }) {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 8) {
                    Question(Copy.notifyQuestion(trimmedName))
                    Text(Copy.notifyNote(trimmedName))
                        .font(Typo.body)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("요일")
                    HStack(spacing: 6) {
                        ForEach(1...7, id: \.self) { day in
                            ChoiceChip(title: DateText.weekdays[day - 1], selected: notifyWeekday == day) {
                                notifyWeekday = day
                            }
                            .accessibilityLabel(DateText.weekday(day))
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("시간")
                    HStack(spacing: 8) {
                        ForEach(Self.quickTimes, id: \.hour) { option in
                            ChoiceChip(title: option.title, selected: hour(of: notifyTime) == option.hour
                                       && minute(of: notifyTime) == 0) {
                                withAnimation(Motion.standard) { notifyTime = Self.time(hour: option.hour) }
                            }
                        }
                    }
                    DatePicker("알림 시간", selection: $notifyTime, in: Self.allowedTimes, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                        .frame(height: 150)
                        .clipped()
                    Text("아침 8시부터 밤 9시 사이에서 고를 수 있어요.")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .sensoryFeedback(.selection, trigger: notifyWeekday)
        } footer: {
            Button("\(DateText.weekday(notifyWeekday)) \(timeText)에 받을게요") { start(withNotifications: true) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isFinishing)
            Button("알림 없이 시작하기") { start(withNotifications: false) }
                .buttonStyle(QuietButtonStyle())
                .disabled(isFinishing)
        }
    }

    // MARK: 알림 시간 도구

    private static let quickTimes: [(title: String, hour: Int)] = [("아침 9시", 9), ("낮 1시", 13), ("저녁 8시", 20)]

    /// 오늘 날짜의 hour시 0분
    private static func time(hour: Int, minute: Int = 0) -> Date {
        Cycle.calendar.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    }

    /// 기획서 규칙: 편지 알림은 08~21시 안에서만
    private static var allowedTimes: ClosedRange<Date> { time(hour: 8)...time(hour: 21) }

    private func hour(of date: Date) -> Int { Cycle.calendar.component(.hour, from: date) }
    private func minute(of date: Date) -> Int { Cycle.calendar.component(.minute, from: date) }

    private var timeText: String {
        notifyTime.formatted(.dateTime.locale(Locale(identifier: "ko_KR")).hour().minute())
    }

    /// 시작 버튼은 처음 한 번만 동작해요.
    private func start(withNotifications: Bool) {
        guard !isFinishing, let emotion else { return }
        isFinishing = true
        Task {
            if withNotifications { _ = await Notifier.requestAuthorization() }
            let now = AppClock.now
            let plant = Plant(name: trimmedName, orgCode: "", createdAt: now)
            plant.notifyOn = withNotifications
            plant.notifyWeekday = notifyWeekday
            plant.notifyHour = hour(of: notifyTime)
            plant.notifyMinute = minute(of: notifyTime)
            context.insert(plant)
            let shelved = Librarian.shelve(context: context, photo: photo, emotion: emotion, kind: .first, now: now)
            Librarian.seal(context: context, starter: starter, body: text, bookNumber: shelved.book.number, now: now)
            await AppSync.refresh(context: context)
        }
    }
}

/// 고르는 칩 — 고른 것은 초록 바탕, 아닌 것은 옅은 바탕. 두툼하게 눌려요.
struct ChoiceChip: View {
    let title: String
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.callout.weight(.semibold))
                .foregroundStyle(selected ? Palette.onPrimary : Palette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 6)
                .chunky(RoundedRectangle(cornerRadius: 12, style: .continuous),
                        face: selected ? Palette.primary : Palette.surfaceSunken,
                        edge: selected ? Palette.primaryEdge : Palette.line, depth: 3)
        }
        .buttonStyle(PressableStyle(scale: 0.95))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
