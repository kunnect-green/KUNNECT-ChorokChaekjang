import SwiftUI

/// 초록책장의 주인공 — 화분 속 다육식물 캐릭터
/// 이미지 파일 없이 도형으로만 그려서 앱과 위젯 어디서든 같은 모습이에요.
/// - stage: 성장 단계(0~4). 쌓인 장 수에 따라 잎이 늘어요.
/// - water: 물 상태. 목마를수록 잎이 살짝 벌어지고 색이 옅어져요. 시들거나 죽지는 않아요.
///
/// 움직임 구조 — 듀오링고 캐릭터처럼 '몸 상태'와 '입 상태'가 동시에 돌아요.
/// 듀오링고는 Rive의 상태 머신으로 몸·표정·입 모양을 따로 돌려 겹치고, 결과에 따라 마지막 표정을 바꿔요.
/// 초록책장은 외부 라이브러리 없이, 매 프레임 '자세(Pose)'를 계산하는 함수 하나가 그 상태 머신 역할을 해요.
///   입력: reaction(한 번 하는 반응) · mood(머무는 표정) · held(꾹 누름) · speech(말) · thinking · gaze
///
/// 움직임 원칙
/// 1. 가만히 있어도 살아 있어요. 숨 쉬기, 눈 깜빡임, 두리번거림, 가끔 끄덕임이 늘 바탕에 깔려요.
/// 2. 몸·잎·눈·입을 따로 움직여 겹쳐요. 잎은 몸보다 조금 늦게 따라와서(뒤따름) 말랑해 보여요.
/// 3. 똑같은 동작이 되풀이되지 않게, 깜빡임 간격과 두리번거림을 매번 조금씩 달리해요.
/// 4. 누르면 매번 다른 표정으로 반응해요(키득·깜짝·윙크·쑥스·흥얼·살랑). 연달아 누르면 간질간질 → 어질어질.
/// 5. 말할 때는 말풍선 글자의 한글 모음에 맞춰 입 모양이 바뀌어요(PlantVoice.swift).
/// 6. 고른 마음은 판정하지 않고 따라 비춰요(mood). 정답·오답 표정은 없어요.
/// 7. 뛰어도 6pt 안쪽, 넘침은 작게. 모든 변화는 부드럽게 들어가고 부드럽게 멈춰요.
/// 8. '동작 줄이기'를 켠 사람에게는 움직이지 않는 그림과 표정 변화만 보여 줘요.
struct PlantArtView: View {
    var stage: Int
    var water: WaterState
    /// true면 숨 쉬고, 깜빡이고, 바람에 잎이 흔들려요. 위젯처럼 움직일 수 없는 곳에서는 false로 둬요.
    var sway: Bool = false
    /// 첫 화면 인트로처럼 단계별로 등장시킬 때 써요. nil이면 늘 보던 모습이에요.
    var intro: Intro? = nil
    /// 바라보는 방향 (x·y 모두 -1...1, 위가 -). nil이면 스스로 가끔 두리번거려요.
    var gaze: CGPoint? = nil
    /// 지금 하고 있는 반응
    var reaction: Reaction? = nil
    /// 생각하는 중 — 한 줄을 읽고 답장을 쓰는 동안
    var thinking: Bool = false
    /// 움직이지 않는 그림일 때 잠깐 보여 줄 표정 ('동작 줄이기'를 켠 사람용).
    /// 몸은 그대로 두고 눈·입·볼만 바뀌어요. 바깥에서 withAnimation으로 바꾸면 스르르 겹쳐 바뀌어요.
    var expression: Reaction.Kind? = nil
    /// 머무는 표정 — 고른 마음을 따라 비춰요. 바뀌면 0.6초 동안 섞이며 넘어가요.
    var mood: Mood? = nil
    /// 꾹 누르고 있는 중 — 눈을 편히 감고 볼이 발그레해지며 하트가 떠올라요.
    var held: Bool = false
    /// 말하는 중 — 글자에 맞춰 입 모양이 바뀌어요.
    var speech: PlantSpeech? = nil

    /// 인트로 단계 값 — 바깥에서 withAnimation으로 바꾸면 그대로 움직여요.
    struct Intro {
        /// 화분 크기 (0 = 안 보임, 1 = 다 나옴)
        var pot: CGFloat = 1
        /// 잎이 핀 정도 (0 = 안 핌, 1 = 다 핌). 잎마다 조금씩 늦게 펴져요.
        var bloom: CGFloat = 1
        /// 눈을 뜬 정도 (1 = 뜸, 0.1 = 감음)
        var eyes: CGFloat = 1
        /// 활짝 웃는 얼굴 (눈은 ^ ^, 입은 크게)
        var beaming: Bool = false
    }

    /// 한 번 하고 끝나는 반응
    struct Reaction: Equatable {
        enum Kind: Equatable, CaseIterable {
            /// 살랑 — 눈웃음, 볼이 발그레, 잎이 물결처럼 살랑
            case pet
            /// 물 마시기 — 눈을 편히 감고 '아~', 잎이 위로 모이며 쭉 펴져요
            case drink
            /// 축하 — 눈웃음, 잎을 활짝 펴고 작은 반짝임이 떠올라요
            case cheer
            /// 키득 — 살짝 움츠렸다 폴짝, 입을 크게 벌려 웃고 키득키득 들썩여요
            case giggle
            /// 깜짝 — 눈이 동그랗게 커지고 눈썹이 올라가며 '오' 입. 머리 위에 느낌표
            case surprise
            /// 윙크 — 한쪽 눈을 찡긋, 고개를 갸웃. 눈가에 반짝임
            case wink
            /// 쑥스 — 아래 옆을 보며 볼이 빨개지고 잎을 오므려요. 작은 하트
            case shy
            /// 흥얼 — 눈을 감고 '오' 입으로 흥얼, 좌우로 흔들. 음표가 떠올라요
            case hum
            /// 간질간질 — 연달아 누를 때. 크게 웃으며 파르르 떨어요
            case tickle
            /// 어질어질 — 더 연달아 누를 때. 빙글 눈, 휘청, 머리 위로 별이 돌아요
            case dizzy
            /// 끄덕 — 고른 마음을 "응" 하고 받아 줄 때. 표정은 그대로 두고 고개만 끄덕여요
            case nod
        }
        var kind: Kind
        var start: Date = .now

        var duration: Double {
            switch kind {
            case .pet: 1.6
            case .drink: 2.4
            case .cheer: 3.0
            case .giggle: 1.4
            case .surprise: 1.3
            case .wink: 1.3
            case .shy: 1.8
            case .hum: 2.2
            case .tickle: 1.2
            case .dizzy: 2.4
            case .nod: 0.9
            }
        }
    }

    /// 머무는 표정 — 감정 카드의 색 그룹을 따라 비춰요. (판정하지 않아요)
    enum Mood: Equatable {
        /// 햇빛 — 환하게 웃고 잎을 살짝 펴요
        case bright
        /// 잎 — 편안한 미소, 눈이 살짝 풀려요
        case content
        /// 흙 — 함께 쉬듯 눈을 감고 잎을 내려놓아요
        case restful
        /// 비 — 다정한 눈썹, 숨이 깊고 느려져 함께 숨을 골라요
        case steady
    }

    /// 씨앗으로 들인 꾸밈 (홈에서 넣어 줘요. 위젯·예시 사진에는 없어요)
    @Environment(\.decor) private var decor
    @Environment(\.librarianGlasses) private var glasses
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// 화면에 보이는 동안만 true (다른 탭으로 가면 false)
    @State private var isOnScreen = false

    // 툭 바뀌면 안 되는 값들 — 바뀐 순간과 이전 값을 기억해 두고, 매 프레임 그 사이를 부드럽게 이어요.
    @State private var gazeX = Shift(value: 0)
    @State private var gazeY = Shift(value: 0)
    /// 스스로 두리번거리는 정도 (손이 닿아 있는 동안은 0)
    @State private var idleWeight = Shift(value: 1)
    @State private var think: Shift?
    @State private var spread: Shift?
    @State private var moodFrom = MoodDelta()
    @State private var moodTo = MoodDelta()
    @State private var moodShift = Shift(value: 1)
    @State private var holdShift = Shift(value: 0)

    /// 숨 쉬고 반응하는 모습으로 그릴지
    private var animated: Bool { sway && !reduceMotion }
    /// 실제로 매 프레임 다시 그릴지 — 안 보이거나 앱이 뒤로 가면 멈춰서 배터리를 아껴요.
    private var running: Bool { animated && isOnScreen && scenePhase == .active }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !running)) { timeline in
                let live = running
                let date = timeline.date
                let pose = pose(at: date, live: live)
                canvas(pose, time: live ? date.timeIntervalSinceReferenceDate : 0)
            }
            .frame(width: 200, height: 200)
            .scaleEffect(side / 200)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
        .onChange(of: gaze) { old, new in
            let now = Date()
            let current = effectiveGaze(at: now)
            gazeX = Shift(from: current.x, to: Double(new?.x ?? 0), start: now, duration: 0.35)
            gazeY = Shift(from: current.y, to: Double(new?.y ?? 0), start: now, duration: 0.35)
            if (old == nil) != (new == nil) {
                // 손이 닿으면 두리번거림을 바로 멈추고, 떼면 천천히 다시 시작해요.
                idleWeight = Shift(from: new == nil ? 0 : 1, to: new == nil ? 1 : 0,
                                   start: now, duration: new == nil ? 1.2 : 0.001)
            }
        }
        .onChange(of: thinking) { _, new in
            let now = Date()
            let current = think?.value(at: now) ?? (new ? 0 : 1)
            think = Shift(from: current, to: new ? 1 : 0, start: now, duration: 0.7)
        }
        .onChange(of: water) { old, new in
            let now = Date()
            let current = spread?.value(at: now) ?? Self.spread(for: old)
            spread = Shift(from: current, to: Self.spread(for: new), start: now, duration: 1.4)
        }
        .onChange(of: mood, initial: true) { old, new in
            let now = Date()
            guard old != new else {
                moodFrom = MoodDelta(new)
                moodTo = MoodDelta(new)
                moodShift = Shift(value: 1)
                return
            }
            // 바뀌는 중에 또 바뀌어도 지금 보이는 표정에서 이어 가요.
            moodFrom = currentMood(at: now)
            moodTo = MoodDelta(new)
            moodShift = Shift(from: 0, to: 1, start: now, duration: 0.6)
        }
        .onChange(of: held) { _, new in
            let now = Date()
            let current = holdShift.value(at: now)
            holdShift = Shift(from: current, to: new ? 1 : 0, start: now, duration: new ? 0.3 : 0.7)
        }
        .accessibilityElement()
        .accessibilityLabel("화분 속 식물 그림")
    }

    // MARK: - 한 프레임의 자세

    /// 한 프레임에서 몸·잎·얼굴이 어떤 모습인지
    private struct Pose {
        /// 숨 (-1...1). 몸이 먼저, 잎이 조금 늦게 따라와요.
        var breath: Double = 0
        var leafBreath: Double = 0
        /// 숨의 세기 (목마르면 얕아요)
        var breathDepth: Double = 0.014
        /// 바람에 잎 전체가 기우는 각도(도)
        var lean: Double = 0
        /// 몸 전체가 갸웃하는 각도(도)
        var tilt: Double = 0
        /// 위로 쭉 펴지는 정도 (0...0.03)
        var stretch: Double = 0
        /// 폴짝 뛴 높이(pt, 위가 +)
        var hop: Double = 0
        /// 찌그러짐(+)과 늘어남(-) — 바닥을 기준으로 옆으로 넓어지거나 위로 길어져요
        var squash: Double = 0
        /// 눈을 뜬 정도 (1 = 뜸)
        var eyeOpen: CGFloat = 1
        /// 웃는 눈 ^ ^ (0...1)
        var happy: Double = 0
        /// 편히 감은 눈 ‿ ‿ (0...1)
        var rest: Double = 0
        /// 왼쪽(화면 기준) 눈만 찡긋 (0...1)
        var wink: Double = 0
        /// 눈이 동그랗게 커지는 정도 (0...1)
        var wide: Double = 0
        /// 빙글 눈 (0...1)
        var spiral: Double = 0
        /// 눈썹 — 위로 올라감(놀람)과 안쪽이 올라감(다정함)
        var brow: Double = 0
        var browSoft: Double = 0
        /// 얼굴(눈·입)이 아래로 내려간 정도(pt) — 끄덕일 때
        var faceDrop: Double = 0
        /// 바라보는 방향 (-1...1)
        var gaze: CGPoint = .zero
        /// 볼 빛 (0...1)
        var blush: Double = 0.5
        /// 쑥스러울 때 볼 위 빗금 (0...1)
        var blushLines: Double = 0
        /// 입꼬리 (0 보통, 1 활짝, -면 살짝 다묾)
        var smile: Double = 0
        /// 입 벌림·동그람·옆으로 넓음 (0...1)
        var mouthOpen: Double = 0
        var mouthRound: Double = 0
        var mouthWide: Double = 0
        /// 잎이 벌어진 정도 (목마르면 커져요)
        var spread: Double = 1
        /// 잎이 위로 모이는 정도 (+면 모이고, -면 활짝 펴져요)
        var perk: Double = 0
        /// 잎 물결 세기와 위상
        var wave: Double = 0
        var wavePhase: Double = 0
        /// 반응 효과(하트·음표 등)와 시작한 뒤 지난 시간(초)
        var effect: (kind: Reaction.Kind, elapsed: Double)?
        /// 꾹 누르는 정도 (0...1) — 하트가 계속 떠올라요
        var hold: Double = 0
    }

    private func pose(at date: Date, live: Bool) -> Pose {
        var p = Pose()
        let thirsty = water == .thirsty
        let targetSpread = Self.spread(for: water)

        if let intro {
            p.eyeOpen = intro.eyes
            p.happy = intro.beaming ? 1 : 0
            p.blush = intro.beaming ? 0.85 : 0.5
            p.smile = intro.beaming ? 1 : 0
            p.spread = targetSpread
            return p
        }

        guard live else { return stillPose(thirsty: thirsty, targetSpread: targetSpread) }

        let t = date.timeIntervalSinceReferenceDate
        let md = currentMood(at: date)
        p.spread = (spread?.value(at: date) ?? targetSpread) + md.spreadAdd

        // ① 숨 — 몸이 먼저 부풀고, 잎은 0.7라디안 늦게 따라 올라와요. 마음 따라 숨의 길이와 깊이가 바뀌어요.
        let period = (thirsty ? 4.6 : 3.8) * md.periodMul
        let phase = 2 * .pi * t / period
        p.breath = sin(phase)
        p.leafBreath = sin(phase - 0.7)
        p.breathDepth = (thirsty ? 0.009 : 0.014) * md.breathMul

        // ② 바람 — 아주 약하게
        p.lean = sin(t * 0.8) * 1.0 * gust(t)

        // ③ 깜빡임 — 간격이 매번 달라요. 목마르면 졸린 듯 반쯤 감겨요.
        p.eyeOpen = blinkOpenness(t) * (thirsty ? 0.72 : 1) * CGFloat(md.eyeOpenMul)

        // ④ 눈길 — 손이 닿으면 손 쪽을, 아니면 가끔 스스로 두리번거려요. 보는 쪽으로 몸도 아주 살짝 기울어요.
        //    위를 올려다볼 때는 눈썹도 살짝 올라가요(듀오링고 캐릭터의 평소 눈썹 움직임).
        let g = effectiveGaze(at: date)
        p.gaze = g
        p.tilt = Double(g.x) * 1.2
        let idleUp = Double(-idleGlance(t).y) * idleWeight.value(at: date)
        p.brow = max(0, idleUp) * 0.9

        // ⑤ 가끔 끄덕 — 9초마다 열 번에 네 번쯤, 고개를 살짝 숙였다 들어요.
        let nod = idleNod(t)
        p.faceDrop = 1.6 * nod
        p.hop -= 0.8 * nod
        p.squash += 0.012 * nod

        // ⑥ 생각 중 — 눈을 위로, 고개를 갸웃, 입은 살짝 다물어요.
        let thinking = think?.value(at: date) ?? (self.thinking ? 1 : 0)
        if thinking > 0 {
            let th = CGFloat(thinking)
            p.gaze = CGPoint(x: p.gaze.x * (1 - th) + 0.55 * th,
                             y: p.gaze.y * (1 - th) - 0.8 * th)
            p.tilt += 5 * thinking
            p.smile -= 0.5 * thinking
            p.brow = max(p.brow, 0.4 * thinking)
        }

        // ⑦ 머무는 표정 — 반응이 시작되면 그동안은 반응에 자리를 비켜 줘요.
        let rEnv = reactionEnvelope(at: date)
        applyMood(md, weight: 1 - 0.85 * rEnv, to: &p)

        // ⑧ 반응
        if let reaction {
            let elapsed = date.timeIntervalSince(reaction.start)
            let q = elapsed / reaction.duration
            if q >= 0, q <= 1 {
                applyReaction(reaction.kind, elapsed: elapsed, env: rEnv, to: &p)
                p.effect = (reaction.kind, elapsed)
            }
        }

        // ⑨ 꾹 누름 — 포근하게 눈을 감고, 손가락에 기대 살짝 녹아내리듯
        let hold = holdShift.value(at: date)
        if hold > 0 {
            p.hold = hold
            p.rest = max(p.rest, hold * (1 - p.happy))
            p.blush += 0.4 * hold
            p.smile += 0.7 * hold
            p.squash += 0.03 * hold
        }

        // ⑩ 말 — 말하는 동안은 입 모양이 글자를 따라가고, 입을 벌릴 때 머리가 아주 살짝 끄덕여요.
        if let speech, speech.isSpeaking(at: date) {
            let m = speech.mouth(at: date)
            p.mouthOpen = m.open
            p.mouthRound = m.round
            p.mouthWide = m.wide
            p.hop += 0.5 * m.open
        }

        p.smile = min(max(p.smile, -0.6), 1)
        p.blush = min(p.blush, 0.95)
        p.mouthOpen = min(max(p.mouthOpen, 0), 1)
        p.mouthRound = min(max(p.mouthRound, 0), 1)
        p.happy = min(max(p.happy, 0), 1)
        p.rest = min(max(p.rest, 0), 1)
        return p
    }

    /// 움직이지 않는 그림 (위젯, 동작 줄이기) — 표정만 바뀌어요.
    private func stillPose(thirsty: Bool, targetSpread: Double) -> Pose {
        var p = Pose()
        let md = MoodDelta(mood)
        p.spread = targetSpread + md.spreadAdd
        if thirsty { p.eyeOpen = 0.72 }
        applyMood(md, weight: expression == nil ? 1 : 0.15, to: &p)
        switch expression {
        case .pet:
            p.happy = 1; p.blush = 0.85; p.smile = 0.8
        case .drink:
            p.rest = 1; p.blush = 0.7; p.smile = 0.5
        case .cheer:
            p.happy = 1; p.blush = 0.9; p.smile = 1
        case .giggle:
            p.happy = 1; p.blush = 0.85; p.smile = 1; p.mouthOpen = 0.6
        case .surprise:
            p.wide = 1; p.brow = 1; p.mouthRound = 1; p.mouthOpen = 0.5
        case .wink:
            p.wink = 1; p.smile = 0.9; p.blush = 0.7
        case .shy:
            p.blush = 0.95; p.blushLines = 1; p.smile = 0.5; p.gaze = CGPoint(x: 0.5, y: 0.6)
        case .hum:
            p.rest = 1; p.mouthRound = 0.8; p.mouthOpen = 0.3
        case .tickle:
            p.happy = 1; p.mouthOpen = 0.85; p.smile = 1; p.blush = 0.9
        case .dizzy:
            p.spiral = 1; p.mouthOpen = 0.3; p.mouthRound = 0.4
        case .nod, nil:
            break
        }
        if held {
            p.rest = 1; p.blush = 0.9; p.smile = 0.8
        }
        return p
    }

    /// 반응의 세기 — 천천히 들어가서(앞 14%) 머물다가 천천히 빠져요(뒤 32%).
    private func reactionEnvelope(at date: Date) -> Double {
        guard let reaction else { return 0 }
        let q = date.timeIntervalSince(reaction.start) / reaction.duration
        guard q >= 0, q <= 1 else { return 0 }
        return smoothstep(0, 0.14, q) * (1 - smoothstep(0.68, 1, q))
    }

    private func applyMood(_ md: MoodDelta, weight w: Double, to p: inout Pose) {
        guard w > 0 else { return }
        p.smile += md.smile * w
        p.blush += md.blush * w
        p.rest = max(p.rest, md.rest * w)
        p.mouthOpen = max(p.mouthOpen, md.mouthOpen * w)
        p.wide += md.wide * w
        p.browSoft = max(p.browSoft, md.browSoft * w)
        p.perk += md.perk * w
    }

    /// 반응마다의 몸·얼굴. elapsed는 시작한 뒤 지난 시간(초), env는 0→1→0 세기.
    private func applyReaction(_ kind: Reaction.Kind, elapsed e: Double, env: Double, to p: inout Pose) {
        switch kind {
        case .pet:
            p.happy = env
            p.blush += 0.35 * env
            p.smile += 0.8 * env
            p.wave = env
            p.wavePhase = e * 2 * .pi * 1.1

        case .drink:
            p.rest = env
            p.stretch = 0.03 * env
            p.perk = env
            p.smile += 0.5 * env
            p.blush += 0.2 * env

        case .cheer:
            p.happy = env
            p.blush += 0.4 * env
            p.smile += env
            p.perk = -0.7 * env
            p.stretch = 0.015 * env
            p.wave = 0.8 * env
            p.wavePhase = e * 2 * .pi * 0.9

        case .giggle:
            // 예비 동작(살짝 움츠림) → 폴짝(늘어남) → 착지(찌그러짐) → 키득키득 들썩
            p.squash += 0.06 * bump(e, 0, 0.12)
            p.hop += 6 * bump(e, 0.10, 0.46)
            p.squash -= 0.05 * bump(e, 0.10, 0.46)
            p.squash += 0.05 * bump(e, 0.46, 0.60)
            let giggleDecay = max(0, 1 - (e - 0.6) / 0.7)
            if e > 0.6 { p.hop += 1.4 * abs(sin((e - 0.6) * 2 * .pi * 3.2)) * giggleDecay }
            p.happy = env
            p.smile += env
            p.mouthOpen = max(p.mouthOpen, (0.7 + 0.15 * sin(e * 20)) * env)
            p.blush += 0.35 * env
            p.perk = -0.25 * env

        case .surprise:
            // 순간 쭉 늘어나며 살짝 뒤로, 잎은 놀라 위로 모여요.
            let jolt = smoothstep(0, 0.08, e) - 0.6 * smoothstep(0.08, 0.35, e)
            p.squash -= 0.07 * jolt * (1 - smoothstep(0.9, 1.3, e))
            p.hop += 2.5 * bump(e, 0, 0.25)
            p.tilt -= 3 * env
            p.wide = env
            p.brow = max(p.brow, env)
            p.mouthRound = env
            p.mouthOpen = max(p.mouthOpen, 0.55 * env)
            p.smile -= 0.2 * env
            p.perk = 0.5 * env

        case .wink:
            p.wink = env
            p.smile += 0.9 * env
            p.tilt += 4 * env
            p.blush += 0.2 * env
            p.hop += 1.5 * bump(e, 0, 0.3)

        case .shy:
            // 아래 옆을 보며 볼이 빨개지고, 잎을 오므리고 좌우로 살랑
            let look = CGFloat(env)
            p.gaze = CGPoint(x: p.gaze.x * (1 - look) + 0.6 * look,
                             y: p.gaze.y * (1 - look) + 0.7 * look)
            p.blush += 0.5 * env
            p.blushLines = env
            p.smile += 0.45 * env
            p.perk = 0.8 * env
            p.tilt += 2.2 * sin(e * 2 * .pi * 0.9) * env
            p.squash += 0.02 * env

        case .hum:
            let beat = 0.5 + 0.5 * sin(e * 2 * .pi * 2.2)
            p.rest = env
            p.mouthRound = 0.8 * env
            p.mouthOpen = max(p.mouthOpen, (0.25 + 0.2 * beat) * env)
            p.tilt += 3.2 * sin(e * 2 * .pi * 0.75) * env
            p.lean += 2 * sin(e * 2 * .pi * 0.75 - 0.6) * env
            p.smile += 0.3 * env

        case .tickle:
            let shiver = sin(e * 2 * .pi * 13)
            p.happy = env
            p.mouthOpen = max(p.mouthOpen, 0.9 * env)
            p.smile += env
            p.blush += 0.45 * env
            p.tilt += 3.2 * shiver * env
            p.squash += 0.03 * sin(e * 2 * .pi * 13 + 1) * env
            p.hop += 1.2 * abs(sin(e * 2 * .pi * 6)) * env
            p.perk = -0.3 * env

        case .dizzy:
            // 빙글 눈으로 휘청 — 처음엔 크게, 점점 잦아들어요.
            let settle = env * (1 - smoothstep(0.6, 2.4, e))
            p.spiral = env
            p.tilt += 6 * sin(e * 2 * .pi * 1.1) * settle
            p.lean += 4 * sin(e * 2 * .pi * 1.1 - 0.8) * settle
            p.mouthOpen = max(p.mouthOpen, 0.3 * env)
            p.mouthRound = 0.4 * env
            p.smile -= 0.1 * env

        case .nod:
            // 두 번 끄덕 — 첫 번째는 깊게, 두 번째는 얕게
            let n = bump(e, 0.05, 0.4) + 0.55 * bump(e, 0.42, 0.75)
            p.faceDrop += 2.6 * n
            p.hop -= 1.6 * n
            p.squash += 0.025 * n
            p.eyeOpen *= CGFloat(1 - 0.25 * n)
        }
    }

    /// 지금 보이는 머무는 표정 (이전 표정과 새 표정을 섞은 값)
    private func currentMood(at date: Date) -> MoodDelta {
        moodFrom.mixed(with: moodTo, moodShift.value(at: date))
    }

    /// 지금 바라보는 방향 (손 쪽 + 스스로 두리번거림)
    private func effectiveGaze(at date: Date) -> CGPoint {
        let t = date.timeIntervalSinceReferenceDate
        let idle = idleGlance(t)
        let w = idleWeight.value(at: date)
        return CGPoint(x: gazeX.value(at: date) + idle.x * w,
                       y: gazeY.value(at: date) + idle.y * w)
    }

    /// 바람의 세기 (0.55~1). 아주 느리게 오르내려서 가끔 살랑 부는 느낌을 줘요.
    private func gust(_ t: Double) -> Double {
        0.775 + 0.225 * sin(t * 0.37) * cos(t * 0.13)
    }

    /// 잎 하나가 바람에 기우는 각도(도). 잎마다 위상이 달라 같이 움직이지 않고, 바깥쪽 잎일수록 조금 더 흔들려요.
    private func leafSway(_ t: Double, index: Int, angle: Double) -> Double {
        guard t != 0 else { return 0 }
        let phase = Double(index) * 0.9
        let reach = 1 + abs(angle) / 90
        let wave = sin(t * 1.25 + phase) * 0.7 + sin(t * 2.6 + phase * 1.7) * 0.3
        return wave * 1.8 * reach * gust(t)
    }

    /// 눈을 뜬 정도 (1 = 뜸). 4초마다 한 번씩, 그 안에서 깜빡이는 때가 매번 달라요.
    /// 열 번에 세 번쯤은 두 번 연달아 깜빡여요.
    private func blinkOpenness(_ t: Double) -> CGFloat {
        let span = 4.0
        let cycle = Int(floor(t / span))
        let local = t - Double(cycle) * span
        let start = 0.4 + Self.random(cycle, 1) * 2.6
        var closed = Self.blinkCurve(local - start)
        if Self.random(cycle, 2) < 0.28 {
            closed = max(closed, Self.blinkCurve(local - start - 0.34))
        }
        return CGFloat(1 - closed * 0.92)
    }

    /// 한 번의 깜빡임 — 감을 땐 조금 빠르게(0.09초), 뜰 땐 천천히(0.15초)
    private static func blinkCurve(_ x: Double) -> Double {
        switch x {
        case ..<0: 0
        case ..<0.09: easeIn(x / 0.09)
        case ..<0.13: 1
        case ..<0.28: 1 - easeOut((x - 0.13) / 0.15)
        default: 0
        }
    }

    /// 스스로 두리번거리기 — 7초마다 열 번에 여섯 번쯤, 왼쪽이나 오른쪽(가끔 위)을 1~2초 바라봤다 돌아와요.
    private func idleGlance(_ t: Double) -> CGPoint {
        let span = 7.0
        let cycle = Int(floor(t / span))
        let local = t - Double(cycle) * span
        guard Self.random(cycle, 11) < 0.6 else { return .zero }
        let start = 1.0 + Self.random(cycle, 12) * 2.5
        let hold = 1.3 + Self.random(cycle, 13) * 0.8
        let ramp = 0.5
        let env = smoothstep(start, start + ramp, local)
            * (1 - smoothstep(start + ramp + hold, start + 2 * ramp + hold, local))
        let direction: Double = Self.random(cycle, 14) < 0.5 ? -1 : 1
        let up: Double = Self.random(cycle, 15) < 0.3 ? -0.5 : 0
        return CGPoint(x: direction * 0.8 * env, y: up * env)
    }

    /// 가끔 끄덕 (0...1) — 9초마다 열 번에 네 번쯤, 0.7초 동안
    private func idleNod(_ t: Double) -> Double {
        let span = 9.0
        let cycle = Int(floor(t / span))
        guard Self.random(cycle, 21) < 0.4 else { return 0 }
        let local = t - Double(cycle) * span
        let start = 1.5 + Self.random(cycle, 22) * 5
        return bump(local, start, start + 0.7)
    }

    // MARK: - 그리기

    private func canvas(_ pose: Pose, time t: Double) -> some View {
        // 화분 윗면이 숨·기지개로 올라간 만큼, 흙과 잎도 같이 올라가요.
        let rise = 52 * (pose.breathDepth * pose.breath + pose.stretch)
        let leafRise = rise + 0.7 * pose.leafBreath
        let potScaleY = 1 + pose.breathDepth * pose.breath + pose.stretch
        // 부피는 그대로 — 위로 늘면 옆으로 아주 살짝 홀쭉해져요.
        let potScaleX = 1 - 0.4 * (pose.breathDepth * pose.breath + pose.stretch)
        // 뛰면 그림자가 작고 옅어져요.
        let lift = max(pose.hop, 0)
        let shadowScale = max(1 - lift / 30, 0.6)

        return ZStack {
            // 그림자
            Ellipse()
                .fill(Color.black.opacity(0.08 * shadowScale))
                .frame(width: 96 * shadowScale, height: 12 * shadowScale)
                .position(x: 100, y: 186)

            ZStack {
                // 흙
                Ellipse()
                    .fill(Palette.soil)
                    .frame(width: 74, height: 12)
                    .position(x: 100, y: 121)
                    .offset(y: -rise)
                    .opacity(intro.map { Double($0.pot) } ?? 1)

                // 꽃대 (마지막 단계) — 길어서 잎보다 조금 늦게, 조금 더 크게 흔들려요.
                if stage >= 4 {
                    blossom
                        .rotationEffect(.degrees(pose.lean * 1.8 + pose.wave * sin(pose.wavePhase - 2) * 3),
                                        anchor: UnitPoint(x: 0.5, y: 0.58))
                        .scaleEffect(intro?.bloom ?? 1, anchor: UnitPoint(x: 0.5, y: 0.58))
                        .offset(y: -leafRise)
                }

                // 잎 (꽃 핀을 들였으면 바깥 잎 끝에 꽃 한 송이)
                leaves(pose, time: t)
                    .overlay {
                        if decor.contains(.flowerPin), stage >= 1 {
                            FlowerPinDecor()
                                .frame(width: 18, height: 18)
                                .position(Self.pinPoint(stage: stage))
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .rotationEffect(.degrees(pose.lean), anchor: UnitPoint(x: 0.5, y: 0.6))
                    .offset(y: -leafRise)

                // 화분 — 인트로에서는 아래에서 올라와요.
                pot(pose, time: t)
                    .scaleEffect(x: potScaleX, y: potScaleY, anchor: UnitPoint(x: 0.5, y: 0.92))
                    .scaleEffect(intro?.pot ?? 1, anchor: UnitPoint(x: 0.5, y: 0.93))
                    .opacity(intro.map { $0.pot > 0.01 ? 1 : 0 } ?? 1)

                if let effect = pose.effect, effect.kind == .cheer {
                    sparkles(elapsed: effect.elapsed)
                }
            }
            // 찌그러짐·늘어남은 화분 바닥을 기준으로 — 바닥은 땅에 붙어 있고 위쪽만 변해요.
            .scaleEffect(x: 1 + pose.squash, y: 1 - pose.squash, anchor: UnitPoint(x: 0.5, y: 0.92))
            .rotationEffect(.degrees(pose.tilt), anchor: UnitPoint(x: 0.5, y: 0.92))
            .offset(y: -pose.hop)

            effects(pose, time: t)
                .offset(y: -pose.hop * 0.6)
        }
    }

    // MARK: 잎

    private struct LeafSpec {
        let angle: Double
        let length: CGFloat
        let width: CGFloat
        let inner: Bool
    }

    /// 목마를수록 잎이 벌어져요.
    private static func spread(for water: WaterState) -> Double {
        water == .thirsty ? 1.14 : (water == .soon ? 1.06 : 1.0)
    }

    private var specs: [LeafSpec] { Self.specs(for: stage) }

    /// 그림 틀(200×200) 위쪽에서 비어 있는 비율 (0...1).
    /// 틀은 꽃대가 핀 마지막 단계까지 들어가도록 높게 잡혀 있어서, 어린 식물일수록 위가 많이 비어요.
    /// 화면은 이만큼을 잘라 내고 배치하면 이름과 식물 사이가 너무 벌어지지 않아요.
    /// (숨·바람·쓰다듬기로 잎이 움직이는 몫으로 10만큼 여유를 남겨요)
    static func emptyTopFraction(stage: Int) -> CGFloat {
        CGFloat(max(leafTop(stage: stage) - 10, 0) / 200)
    }

    /// 가장 높은 잎 끝의 높이 (200×200 틀 기준)
    private static func leafTop(stage: Int) -> Double {
        let top = specs(for: stage)
            .map { 120 - Double($0.length) * cos(abs($0.angle) * .pi / 180) }
            .min() ?? 120
        return stage >= 4 ? min(top, 16) : top    // 꽃대 끝 꽃잎
    }

    private static func specs(for stage: Int) -> [LeafSpec] {
        func leaf(_ a: Double, _ l: CGFloat, _ w: CGFloat, inner: Bool = false) -> LeafSpec {
            LeafSpec(angle: a, length: l, width: w, inner: inner)
        }
        switch stage {
        case ..<1:
            return [leaf(-28, 38, 22), leaf(28, 38, 22)]
        case 1:
            return [leaf(-46, 52, 28), leaf(46, 52, 28), leaf(0, 58, 30, inner: true)]
        case 2:
            return [leaf(-74, 56, 28), leaf(74, 56, 28), leaf(-38, 64, 32), leaf(38, 64, 32),
                    leaf(-14, 52, 26, inner: true), leaf(14, 52, 26, inner: true)]
        default:
            return [leaf(-86, 58, 28), leaf(86, 58, 28), leaf(-58, 68, 32), leaf(58, 68, 32),
                    leaf(-28, 74, 34), leaf(28, 74, 34), leaf(0, 78, 34),
                    leaf(-30, 50, 26, inner: true), leaf(30, 50, 26, inner: true), leaf(0, 56, 28, inner: true)]
        }
    }

    private func leaves(_ pose: Pose, time t: Double) -> some View {
        let list = specs
        return ZStack {
            ForEach(Array(list.enumerated()), id: \.offset) { index, spec in
                let order = Double(Self.bloomOrder(of: spec, in: list))
                // 가운데 잎부터 바깥 잎 쪽으로 물결이 퍼져 나가요.
                let wave = sin(pose.wavePhase - order * 0.7) * 3.2 * pose.wave * (0.5 + abs(spec.angle) / 90)
                let angle = spec.angle * pose.spread * (1 - 0.1 * pose.perk)
                LeafShape()
                    .fill(
                        LinearGradient(
                            colors: leafColors(inner: spec.inner),
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .overlay(
                        LeafShape().stroke(Palette.leafDeep.opacity(0.25), lineWidth: 1)
                    )
                    .frame(width: spec.width, height: spec.length * 2)
                    // 프레임 가운데가 잎 밑동이라, 그 자리에서부터 자라나요.
                    .scaleEffect(intro?.bloom ?? 1)
                    // 인트로에서는 안쪽 잎부터 바깥쪽 잎 순서로 하나씩, 넘치지 않게 펴져요.
                    .animation(intro == nil ? nil : .spring(response: 0.55, dampingFraction: 0.8)
                                .delay(order * 0.07),
                               value: intro?.bloom)
                    .rotationEffect(.degrees(angle + leafSway(t, index: index, angle: spec.angle) + wave))
                    .position(x: 100, y: 120)
            }
        }
    }

    /// 잎이 펴지는 순서 — 가운데(각도가 작은) 잎이 먼저예요.
    private static func bloomOrder(of spec: LeafSpec, in list: [LeafSpec]) -> Int {
        list.filter { abs($0.angle) < abs(spec.angle) }.count
    }

    private func leafColors(inner: Bool) -> [Color] {
        switch (water, inner) {
        case (.thirsty, false): return [Palette.leafDry, Palette.leaf]
        case (.thirsty, true): return [Palette.leafDry.opacity(0.9), Palette.leafLight]
        case (_, false): return [Palette.leafLight, Palette.leaf]
        case (_, true): return [Palette.leafLight.opacity(0.95), Palette.leafLight]
        }
    }

    private var blossom: some View {
        ZStack {
            Path { p in
                p.move(to: CGPoint(x: 100, y: 116))
                p.addQuadCurve(to: CGPoint(x: 136, y: 34), control: CGPoint(x: 140, y: 80))
            }
            .stroke(Palette.leaf, style: StrokeStyle(lineWidth: 3, lineCap: .round))

            ForEach(0..<5, id: \.self) { i in
                Ellipse()
                    .fill(Palette.blossom)
                    .overlay(Ellipse().stroke(Palette.blossomCenter.opacity(0.5), lineWidth: 0.8))
                    .frame(width: 10, height: 16)
                    .offset(y: -8)
                    .rotationEffect(.degrees(Double(i) * 72))
                    .position(x: 136, y: 32)
            }
            Circle().fill(Palette.blossomCenter).frame(width: 8, height: 8).position(x: 136, y: 32)
        }
    }

    // MARK: 화분 (얼굴이 있는 캐릭터)

    private func pot(_ pose: Pose, time t: Double) -> some View {
        ZStack {
            PotBodyShape()
                .fill(LinearGradient(colors: [Palette.pot, Palette.potShade], startPoint: .top, endPoint: .bottom))
                .frame(width: 200, height: 200)

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Palette.pot)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Palette.potShade.opacity(0.5), lineWidth: 1)
                )
                .frame(width: 92, height: 16)
                .position(x: 100, y: 130)

            face(pose, time: t)

            // 도서관 사서의 동그란 안경
            if glasses {
                GlassesDecor()
                    .frame(width: 54, height: 18)
                    .position(x: 100, y: 151)
            }

            // 씨앗으로 들인 꾸밈 — 화분과 함께 숨 쉬고 찌그러져요.
            if decor.contains(.scarf) {
                ScarfDecor()
                    .frame(width: 104, height: 46)
                    .position(x: 102, y: 147)
                    .transition(.scale.combined(with: .opacity))
            }
            if decor.contains(.ribbon) {
                RibbonDecor()
                    .frame(width: 26, height: 16)
                    .scaleEffect(1.2)
                    .position(x: 62, y: 134)
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }

    /// 꽃 핀 자리 — 왼쪽으로 비스듬히 뻗은 바깥 잎의 끝 가까이 (200×200 틀 기준)
    private static func pinPoint(stage: Int) -> CGPoint {
        let candidates = specs(for: stage).filter { !$0.inner && $0.angle < 0 }
        guard let leaf = candidates.min(by: { abs($0.angle + 40) < abs($1.angle + 40) }) else {
            return CGPoint(x: 70, y: 80)
        }
        let a = leaf.angle * .pi / 180
        let l = Double(leaf.length) * 0.84
        return CGPoint(x: 100 + l * sin(a), y: 120 - l * cos(a))
    }

    /// 얼굴 — 눈·눈썹·볼·입을 따로 그려 겹쳐요. 표정이 바뀔 때는 모양이 서로 스르르 겹쳐 바뀌어요.
    private func face(_ pose: Pose, time t: Double) -> some View {
        let ink = Palette.face
        let gx = pose.gaze.x * 2.2
        let gy = pose.gaze.y * 1.4 + CGFloat(pose.faceDrop)
        let smile = max(pose.smile, 0)
        let grow = 1 + 0.35 * pose.wide

        return ZStack {
            ForEach(0..<2, id: \.self) { side in
                let x: CGFloat = side == 0 ? 88 : 112
                let wink = side == 0 ? pose.wink : 0
                let arc = max(pose.happy, wink)
                let closed = max(arc, pose.rest, pose.spiral)

                // 뜬 눈 — 동그란 눈에 작은 반짝임. 놀라면 커지고 반짝임도 하나 더.
                ZStack {
                    Ellipse().fill(ink).frame(width: 7, height: 8)
                    Circle().fill(Color.white.opacity(0.95))
                        .frame(width: 2.4, height: 2.4)
                        .offset(x: 1.4 - gx * 0.3, y: -1.7 - gy * 0.3)
                        .opacity(pose.eyeOpen > 0.55 ? 1 : 0)
                    Circle().fill(Color.white.opacity(0.8))
                        .frame(width: 1.2, height: 1.2)
                        .offset(x: -1.5, y: 1.6)
                        .opacity(pose.wide)
                }
                .scaleEffect(grow)
                .scaleEffect(x: 1, y: pose.eyeOpen)
                .offset(x: gx, y: gy)
                .position(x: x, y: 151)
                .opacity(1 - closed)

                // 웃는 눈 ^ ^ (윙크하는 쪽도 이 모양)
                HappyEyeShape()
                    .stroke(ink, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .frame(width: 9, height: 4.5)
                    .position(x: x, y: 152 + gy * 0.4)
                    .opacity(arc)

                // 편히 감은 눈 ‿ ‿
                RestEyeShape()
                    .stroke(ink, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .frame(width: 9, height: 3.5)
                    .position(x: x, y: 151 + gy * 0.4)
                    .opacity(pose.rest * (1 - arc))

                // 빙글 눈 @ @
                SpiralShape()
                    .stroke(ink, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                    .frame(width: 10, height: 10)
                    .rotationEffect(.radians(t * (side == 0 ? 6 : -6)))
                    .position(x: x, y: 151)
                    .opacity(pose.spiral)

                // 눈썹 — 평소엔 없고, 놀라거나 다정할 때만 살짝 나타나요.
                BrowShape(arch: CGFloat(pose.brow), innerLift: CGFloat(pose.browSoft), mirrored: side == 1)
                    .stroke(ink, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    .frame(width: 9, height: 6)
                    .position(x: x, y: 142 - 2.5 * pose.brow + gy * 0.6 - 1.5 * pose.wide)
                    .opacity(min(1, max(pose.brow, pose.browSoft) * 1.3))
            }

            // 볼 — 쑥스러우면 빗금이 생겨요.
            ForEach([78.0, 122.0], id: \.self) { x in
                Ellipse()
                    .fill(Palette.blush.opacity(pose.blush))
                    .frame(width: 12 + 2 * smile, height: 7 + smile)
                    .position(x: x, y: 160)
                BlushLinesShape()
                    .stroke(Palette.potShade, style: StrokeStyle(lineWidth: 1, lineCap: .round))
                    .frame(width: 10, height: 5)
                    .position(x: x, y: 160)
                    .opacity(pose.blushLines * 0.8)
            }

            mouth(pose, gx: gx, gy: gy)
        }
    }

    /// 입 — 웃는 입에서 벌어진 입, 동그란 '오' 입까지 한 도형으로 이어져요.
    private func mouth(_ pose: Pose, gx: CGFloat, gy: CGFloat) -> some View {
        let ink = Palette.face
        let thirsty = water == .thirsty && pose.happy == 0 && pose.mouthOpen < 0.1
        let s = pose.smile
        let curve: Double = thirsty ? 0.25 : 1
        let open = pose.mouthOpen
        let round = pose.mouthRound
        let smileDepth = max(8 + 4 * s, 1.5) * curve
        let halfWidth = (13 + 7 * max(s, 0)) / 2 * (1 + 0.25 * pose.mouthWide) * (1 - 0.45 * round)
        var upper = smileDepth * (1 - 0.75 * open)
        var lower = smileDepth + open * 13
        upper += (-(3 + 6 * open) - upper) * round
        lower += ((4 + 10 * open) - lower) * round
        let shape = MouthShape(center: CGPoint(x: 100 + gx * 0.3, y: 0),
                               halfWidth: CGFloat(halfWidth),
                               cornerY: CGFloat(158.5 - 1.2 * max(s, 0) + 1.5 * round) + gy * 0.5,
                               upper: CGFloat(upper), lower: CGFloat(lower))
        let tongue = min(max((open - 0.3) * 3, 0), 1) * (1 - round)

        return ZStack {
            shape.fill(ink).opacity(open > 0.03 ? 1 : 0)
            Ellipse()
                .fill(Palette.blush)
                .frame(width: CGFloat(halfWidth) * 1.3, height: CGFloat(4 + open * 5))
                .position(x: 100 + gx * 0.3, y: shape.cornerY + CGFloat(lower) * 0.5)
                .mask(shape.fill())
                .opacity(tongue)
            shape.stroke(ink, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 200, height: 200)
    }

    // MARK: 반응 효과

    /// 반응마다의 작은 효과. 터지거나 흩날리지 않고, 하나씩 피어올라 천천히 사라져요.
    @ViewBuilder
    private func effects(_ pose: Pose, time t: Double) -> some View {
        ZStack {
            if let effect = pose.effect {
                let e = effect.elapsed
                switch effect.kind {
                case .giggle, .tickle:
                    laughLines(elapsed: e, strength: effect.kind == .tickle ? 1 : smoothstep(0.35, 0.55, e))
                case .surprise:
                    exclamation(elapsed: e)
                case .wink:
                    popSparkle(elapsed: e - 0.15, at: CGPoint(x: 74, y: 138), size: 10)
                case .shy:
                    hearts(elapsed: e - 0.3, count: 2)
                case .hum:
                    notes(elapsed: e)
                case .dizzy:
                    orbitStars(elapsed: e, time: t)
                default:
                    EmptyView()
                }
            }
            if pose.hold > 0.05 {
                heldHearts(time: t, strength: pose.hold)
            }
        }
        .frame(width: 200, height: 200)
        .allowsHitTesting(false)
    }

    /// 키득 — 머리 양옆으로 짧은 선 세 개가 톡톡 튀어요.
    private func laughLines(elapsed e: Double, strength: Double) -> some View {
        let pulse = 0.55 + 0.45 * sin(e * 16)
        let fade = 1 - smoothstep(1.0, 1.35, e)
        return ZStack {
            ForEach([-1.0, 1.0], id: \.self) { side in
                LaughLinesShape(mirrored: side < 0)
                    .stroke(Palette.leafDeep, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: 14, height: 16)
                    .scaleEffect(0.8 + 0.25 * pulse)
                    .position(x: 100 + side * 58, y: 116)
            }
        }
        .opacity(strength * fade * (0.6 + 0.4 * pulse))
    }

    /// 깜짝 — 머리 위로 느낌표가 톡 튀어나왔다 사라져요.
    private func exclamation(elapsed e: Double) -> some View {
        let pop = e < 0.25 ? easeOutBack(min(max(e / 0.25, 0), 1)) : 1
        let fade = 1 - smoothstep(0.85, 1.25, e)
        return ExclamationShape()
            .fill(Palette.potShade)
            .overlay(ExclamationShape().stroke(Color.white.opacity(0.9), lineWidth: 1))
            .frame(width: 8, height: 20)
            .rotationEffect(.degrees(12))
            .scaleEffect(pop)
            .position(x: 152, y: 70)
            .opacity(fade)
    }

    /// 반짝임 하나가 톡 피었다 사라져요.
    private func popSparkle(elapsed e: Double, at point: CGPoint, size: CGFloat) -> some View {
        let q = min(max(e / 0.9, 0), 1)
        return SparkleShape()
            .fill(Palette.sparkle)
            .overlay(SparkleShape().stroke(Color(hex: 0xC4922E).opacity(0.8), lineWidth: 0.8))
            .frame(width: size, height: size)
            .scaleEffect(sin(.pi * q))
            .rotationEffect(.degrees(40 * q))
            .position(point)
            .opacity(e > 0 ? 1 : 0)
    }

    /// 하트가 하나씩 피어올라 살랑이며 떠올라요.
    private func hearts(elapsed e: Double, count: Int) -> some View {
        ZStack {
            ForEach(0..<count, id: \.self) { i in
                let q = min(max((e - Double(i) * 0.35) / 1.3, 0), 1)
                HeartShape()
                    .fill(Palette.blush)
                    .overlay(HeartShape().stroke(Color.white.opacity(0.85), lineWidth: 0.8))
                    .frame(width: 11, height: 10)
                    .scaleEffect(0.6 + 0.4 * sin(.pi * min(q * 1.6, 1)))
                    .position(x: (i == 0 ? 140 : 58) + 4 * sin(q * 7), y: 104 - 34 * q)
                    .opacity(sin(.pi * q))
            }
        }
    }

    /// 꾹 누르는 동안 하트가 0.7초마다 하나씩 떠올라요.
    private func heldHearts(time t: Double, strength: Double) -> some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                let q = (t / 2.1 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                HeartShape()
                    .fill(Palette.blush)
                    .overlay(HeartShape().stroke(Color.white.opacity(0.85), lineWidth: 0.8))
                    .frame(width: 10, height: 9)
                    .position(x: 100 + CGFloat(i - 1) * 30 + 5 * sin(q * 6 + Double(i)), y: 96 - 40 * q)
                    .opacity(sin(.pi * q) * strength)
            }
        }
    }

    /// 흥얼 — 음표가 오른쪽 위로 차례로 떠올라요.
    private func notes(elapsed e: Double) -> some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                let q = min(max((e - 0.2 - Double(i) * 0.5) / 1.3, 0), 1)
                NoteShape()
                    .fill(Palette.leafDeep)
                    .frame(width: 9, height: 13)
                    .rotationEffect(.degrees(-10 + 20 * sin(q * 5)))
                    .position(x: 136 + 22 * q + (i == 1 ? -70 : 0), y: 112 - 44 * q)
                    .opacity(sin(.pi * q))
            }
        }
    }

    /// 어질어질 — 머리 위로 작은 별 세 개가 빙글빙글 돌아요. 앞쪽으로 올 때 조금 커져요.
    private func orbitStars(elapsed e: Double, time t: Double) -> some View {
        let center = CGPoint(x: 100, y: Self.leafTop(stage: stage) - 10)
        let strength = smoothstep(0, 0.2, e) * (1 - smoothstep(2.0, 2.4, e))
        return ZStack {
            ForEach(0..<3, id: \.self) { i in
                let angle = e * 5 + Double(i) * 2 * .pi / 3
                let depth = (sin(angle) + 1) / 2
                SparkleShape()
                    .fill(Palette.sparkle)
                    .overlay(SparkleShape().stroke(Color(hex: 0xC4922E).opacity(0.8), lineWidth: 0.7))
                    .frame(width: 9, height: 9)
                    .scaleEffect(0.7 + 0.5 * depth)
                    .position(x: center.x + 30 * cos(angle), y: center.y + 7 * sin(angle))
                    .opacity((0.55 + 0.45 * depth) * strength)
            }
        }
    }

    // MARK: 반짝임 (축하)

    private static let sparkleSpots: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (48, 72, 11), (154, 58, 13), (34, 118, 8), (168, 110, 9), (100, 24, 10)
    ]

    /// 작은 별이 하나씩 피어올라 천천히 떠오르며 사라져요. 터지거나 흩날리지 않아요.
    private func sparkles(elapsed: Double) -> some View {
        ZStack {
            ForEach(Array(Self.sparkleSpots.enumerated()), id: \.offset) { i, spot in
                let q = min(max((elapsed - 0.2 - Double(i) * 0.16) / 1.6, 0), 1)
                SparkleShape()
                    .fill(i.isMultiple(of: 2) ? Palette.sparkle : Palette.blossom)
                    .overlay(SparkleShape().stroke(Color(hex: 0xC4922E).opacity(0.8), lineWidth: 0.8))
                    .frame(width: spot.size, height: spot.size)
                    .scaleEffect(0.5 + 0.5 * sin(.pi * q))
                    .rotationEffect(.degrees(25 * q))
                    .opacity(sin(.pi * q))
                    .position(x: spot.x, y: spot.y - 12 * q)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - 작은 도구

    /// 같은 칸 번호에는 늘 같은 값을 주는 가짜 난수 (0...1). 매 프레임 계산해도 흔들리지 않아요.
    private static func random(_ index: Int, _ salt: Int) -> Double {
        var x = UInt64(bitPattern: Int64(index &* 73_856_093 ^ salt &* 19_349_663))
        x ^= x >> 33
        x &*= 0xff51afd7ed558ccd
        x ^= x >> 33
        x &*= 0xc4ceb9fe1a85ec53
        x ^= x >> 33
        return Double(x % 10_000) / 10_000
    }
}

// MARK: - 머무는 표정의 값

/// 머무는 표정이 평소 얼굴에 더하는 값. 두 표정 사이를 섞을 수 있게 숫자로만 둬요.
private struct MoodDelta {
    var smile: Double = 0
    var blush: Double = 0
    var rest: Double = 0
    var mouthOpen: Double = 0
    var wide: Double = 0
    var browSoft: Double = 0
    var perk: Double = 0
    var spreadAdd: Double = 0
    var eyeOpenMul: Double = 1
    var breathMul: Double = 1
    var periodMul: Double = 1

    init() {}

    init(_ mood: PlantArtView.Mood?) {
        switch mood {
        case .bright:
            smile = 0.9; blush = 0.3; mouthOpen = 0.3; wide = 0.15; perk = -0.35
        case .content:
            smile = 0.6; blush = 0.1; eyeOpenMul = 0.82; periodMul = 1.2
        case .restful:
            smile = 0.35; rest = 0.75; spreadAdd = 0.06; breathMul = 1.1; periodMul = 1.35
        case .steady:
            smile = 0.25; browSoft = 1; eyeOpenMul = 0.92; breathMul = 2.0; periodMul = 1.55
        case nil:
            break
        }
    }

    func mixed(with o: MoodDelta, _ q: Double) -> MoodDelta {
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * q }
        var r = MoodDelta()
        r.smile = mix(smile, o.smile)
        r.blush = mix(blush, o.blush)
        r.rest = mix(rest, o.rest)
        r.mouthOpen = mix(mouthOpen, o.mouthOpen)
        r.wide = mix(wide, o.wide)
        r.browSoft = mix(browSoft, o.browSoft)
        r.perk = mix(perk, o.perk)
        r.spreadAdd = mix(spreadAdd, o.spreadAdd)
        r.eyeOpenMul = mix(eyeOpenMul, o.eyeOpenMul)
        r.breathMul = mix(breathMul, o.breathMul)
        r.periodMul = mix(periodMul, o.periodMul)
        return r
    }
}

// MARK: - 부드러운 전환

/// 어떤 값이 언제, 어디서 어디로 바뀌는 중인지 — 매 프레임 그 사이 값을 천천히 이어 줘요.
private struct Shift {
    var from: Double
    var to: Double
    var start: Date = .distantPast
    var duration: Double = 0.001

    init(value: Double) {
        from = value
        to = value
    }

    init(from: Double, to: Double, start: Date, duration: Double) {
        self.from = from
        self.to = to
        self.start = start
        self.duration = duration
    }

    func value(at date: Date) -> Double {
        let p = min(max(date.timeIntervalSince(start) / duration, 0), 1)
        return from + (to - from) * easeInOut(p)
    }
}

private func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
    return t * t * (3 - 2 * t)
}

/// start에서 end 사이에 0 → 1 → 0으로 한 번 솟는 곡선
private func bump(_ x: Double, _ start: Double, _ end: Double) -> Double {
    guard x > start, x < end else { return 0 }
    return sin(.pi * (x - start) / (end - start))
}

private func easeIn(_ x: Double) -> Double { x * x }
private func easeOut(_ x: Double) -> Double { 1 - (1 - x) * (1 - x) }
private func easeInOut(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
/// 끝에서 살짝 넘쳤다 돌아오는 곡선 (튀어나오는 느낌표에만 써요)
private func easeOutBack(_ x: Double) -> Double {
    let c1 = 1.70158, c3 = c1 + 1
    return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
}

// MARK: - 도형

/// 아래 중심에서 위로 뻗는 뾰족한 잎. 사각형의 아래 절반은 비워 두어 회전 중심이 잎의 밑동이 되게 했어요.
struct LeafShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let base = CGPoint(x: rect.midX, y: rect.midY)
        let tip = CGPoint(x: rect.midX, y: rect.minY)
        let len = rect.midY - rect.minY
        p.move(to: base)
        p.addQuadCurve(to: tip, control: CGPoint(x: rect.maxX + rect.width * 0.1, y: rect.midY - len * 0.5))
        p.addQuadCurve(to: base, control: CGPoint(x: rect.minX - rect.width * 0.1, y: rect.midY - len * 0.5))
        p.closeSubpath()
        return p
    }
}

/// 위가 넓고 아래가 좁은 화분 몸통 (200×200 좌표 기준)
struct PotBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 200, sy = rect.height / 200
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var p = Path()
        p.move(to: pt(60, 132))
        p.addLine(to: pt(140, 132))
        p.addLine(to: pt(129, 178))
        p.addQuadCurve(to: pt(121, 184), control: pt(128, 184))
        p.addLine(to: pt(79, 184))
        p.addQuadCurve(to: pt(71, 178), control: pt(72, 184))
        p.closeSubpath()
        return p
    }
}

/// 웃는 눈 ( ^ )
struct HappyEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                       control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.9))
        return p
    }
}

/// 편히 감은 눈 ( ‿ )
struct RestEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                       control: CGPoint(x: rect.midX, y: rect.maxY + rect.height * 0.9))
        return p
    }
}

/// 빙글 눈 — 가운데서 바깥으로 두 바퀴 남짓 도는 소용돌이
struct SpiralShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let maxR = min(rect.width, rect.height) / 2
        let steps = 48
        for s in 0...steps {
            let q = Double(s) / Double(steps)
            let a = q * 2.2 * 2 * .pi
            let r = maxR * CGFloat(q)
            let point = CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r)
            if s == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        return p
    }
}

/// 눈썹 — arch는 위로 휘는 정도(놀람), innerLift는 안쪽 끝이 올라가는 정도(다정함)
struct BrowShape: Shape {
    var arch: CGFloat
    var innerLift: CGFloat
    /// 오른쪽 눈썹이면 true (안쪽이 왼쪽이 돼요)
    var mirrored: Bool

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let innerX = mirrored ? rect.minX : rect.maxX
        let outerX = mirrored ? rect.maxX : rect.minX
        let baseY = rect.midY
        let inner = CGPoint(x: innerX, y: baseY - innerLift * rect.height * 0.5)
        let outer = CGPoint(x: outerX, y: baseY + innerLift * rect.height * 0.25)
        let control = CGPoint(x: rect.midX, y: baseY - arch * rect.height * 0.6 - innerLift * rect.height * 0.1)
        p.move(to: outer)
        p.addQuadCurve(to: inner, control: control)
        return p
    }
}

/// 입 — 양쪽 입꼬리와 윗입술·아랫입술 곡선으로 그려요. (200×200 틀의 절대 좌표)
/// upper와 lower가 같으면 다문 입(선), lower가 더 크면 벌린 입, upper가 음수면 동그란 '오' 입이 돼요.
struct MouthShape: Shape {
    var center: CGPoint
    var halfWidth: CGFloat
    var cornerY: CGFloat
    var upper: CGFloat
    var lower: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let left = CGPoint(x: center.x - halfWidth, y: cornerY)
        let right = CGPoint(x: center.x + halfWidth, y: cornerY)
        p.move(to: left)
        p.addQuadCurve(to: right, control: CGPoint(x: center.x, y: cornerY + upper))
        p.addQuadCurve(to: left, control: CGPoint(x: center.x, y: cornerY + lower))
        p.closeSubpath()
        return p
    }
}

/// 원래의 웃는 입 (예전 화면 호환용) — curve가 1이면 웃는 입, 0에 가까울수록 일자
struct SmileShape: Shape {
    var curve: CGFloat = 1
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        let depth = rect.midY + (rect.maxY + rect.height * 0.6 - rect.midY) * curve
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: depth))
        return p
    }
}

/// 쑥스러운 볼 위의 빗금 세 개
struct BlushLinesShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for i in 0..<3 {
            let x = rect.minX + rect.width * (0.2 + 0.3 * CGFloat(i))
            p.move(to: CGPoint(x: x + 1.5, y: rect.minY))
            p.addLine(to: CGPoint(x: x - 1.5, y: rect.maxY))
        }
        return p
    }
}

/// 웃음 선 — 바깥으로 뻗는 짧은 선 세 개
struct LaughLinesShape: Shape {
    var mirrored: Bool
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let origin = CGPoint(x: mirrored ? rect.maxX : rect.minX, y: rect.midY)
        let dir: CGFloat = mirrored ? -1 : 1
        for angle in [-35.0, 0.0, 35.0] {
            let a = angle * .pi / 180
            let start = CGPoint(x: origin.x + dir * 3 * CGFloat(cos(a)), y: origin.y + 3 * CGFloat(sin(a)))
            let end = CGPoint(x: origin.x + dir * rect.width * CGFloat(cos(a)), y: origin.y + rect.width * CGFloat(sin(a)))
            p.move(to: start)
            p.addLine(to: end)
        }
        return p
    }
}

/// 느낌표
struct ExclamationShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        p.addRoundedRect(in: CGRect(x: rect.minX, y: rect.minY, width: w, height: rect.height * 0.66),
                         cornerSize: CGSize(width: w / 2, height: w / 2))
        p.addEllipse(in: CGRect(x: rect.minX + w * 0.05, y: rect.maxY - w * 0.9, width: w * 0.9, height: w * 0.9))
        return p
    }
}

/// 하트
struct HeartShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addCurve(to: CGPoint(x: rect.minX, y: rect.minY + h * 0.3),
                   control1: CGPoint(x: rect.midX - w * 0.1, y: rect.maxY - h * 0.15),
                   control2: CGPoint(x: rect.minX, y: rect.minY + h * 0.6))
        p.addArc(center: CGPoint(x: rect.minX + w * 0.25, y: rect.minY + h * 0.28), radius: w * 0.25,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addArc(center: CGPoint(x: rect.minX + w * 0.75, y: rect.minY + h * 0.28), radius: w * 0.25,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addCurve(to: CGPoint(x: rect.midX, y: rect.maxY),
                   control1: CGPoint(x: rect.maxX, y: rect.minY + h * 0.6),
                   control2: CGPoint(x: rect.midX + w * 0.1, y: rect.maxY - h * 0.15))
        p.closeSubpath()
        return p
    }
}

/// 음표 (♪)
struct NoteShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        let head = CGRect(x: rect.minX, y: rect.maxY - h * 0.36, width: w * 0.62, height: h * 0.36)
        p.addEllipse(in: head)
        p.addRect(CGRect(x: head.maxX - w * 0.14, y: rect.minY, width: w * 0.14, height: h * 0.82))
        p.move(to: CGPoint(x: head.maxX - w * 0.02, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + h * 0.38),
                       control: CGPoint(x: rect.maxX + w * 0.1, y: rect.minY + h * 0.1))
        p.addLine(to: CGPoint(x: rect.maxX - w * 0.1, y: rect.minY + h * 0.42))
        p.addQuadCurve(to: CGPoint(x: head.maxX - w * 0.02, y: rect.minY + h * 0.2),
                       control: CGPoint(x: rect.maxX - w * 0.1, y: rect.minY + h * 0.2))
        p.closeSubpath()
        return p
    }
}

/// 네 갈래 반짝임
struct SparkleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let pinch = r * 0.22
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - r))
        p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + pinch, y: c.y - pinch))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + pinch, y: c.y + pinch))
        p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - pinch, y: c.y + pinch))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - pinch, y: c.y - pinch))
        p.closeSubpath()
        return p
    }
}

#Preview("성장 단계") {
    HStack {
        ForEach(0..<5, id: \.self) { s in
            PlantArtView(stage: s, water: .fine).frame(width: 70, height: 70)
        }
    }
    .padding()
    .background(Palette.background)
}

#Preview("표정 (멈춘 그림)") {
    let kinds: [PlantArtView.Reaction.Kind] = [.giggle, .surprise, .wink, .shy, .hum, .tickle, .dizzy, .pet]
    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4)) {
        ForEach(Array(kinds.enumerated()), id: \.offset) { _, kind in
            PlantArtView(stage: 2, water: .fine, expression: kind).frame(height: 90)
        }
    }
    .padding()
    .background(Palette.background)
}

#Preview("머무는 표정") {
    HStack {
        PlantArtView(stage: 2, water: .fine, sway: true, mood: .bright)
        PlantArtView(stage: 2, water: .fine, sway: true, mood: .content)
        PlantArtView(stage: 2, water: .fine, sway: true, mood: .restful)
        PlantArtView(stage: 2, water: .fine, sway: true, mood: .steady)
    }
    .frame(height: 110)
    .padding()
    .background(Palette.background)
}

// MARK: - 식물 꾸밈

/// 화분 앞 리본
private struct RibbonDecor: View {
    private let color = Color(hex: 0xE5707A)
    private let shade = Color(hex: 0xB9485A)

    var body: some View {
        ZStack {
            Ellipse().fill(color).frame(width: 12, height: 9).rotationEffect(.degrees(-18)).offset(x: -6)
            Ellipse().fill(color).frame(width: 12, height: 9).rotationEffect(.degrees(18)).offset(x: 6)
            Path { p in
                p.move(to: CGPoint(x: 12, y: 9)); p.addLine(to: CGPoint(x: 8, y: 16))
                p.move(to: CGPoint(x: 14, y: 9)); p.addLine(to: CGPoint(x: 18, y: 16))
            }
            .stroke(shade, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            Circle().fill(shade).frame(width: 6, height: 6)
        }
    }
}

/// 잎 끝의 꽃 핀
private struct FlowerPinDecor: View {
    var body: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                Ellipse()
                    .fill(Color(hex: 0xFFF3C4))
                    .overlay(Ellipse().stroke(Color(hex: 0xE8C35A), lineWidth: 0.8))
                    .frame(width: 6, height: 9)
                    .offset(y: -4.5)
                    .rotationEffect(.degrees(Double(i) * 72))
            }
            Circle().fill(Color(hex: 0xF2A65A)).frame(width: 5, height: 5)
        }
    }
}

/// 화분 테두리의 목도리 — 띠 하나와 오른쪽으로 늘어진 끝자락
private struct ScarfDecor: View {
    private let color = Color(hex: 0x4F87B5)
    private let stripe = Color(hex: 0xE9F1F7)

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 띠
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(color)
                .frame(width: 98, height: 11)
                .overlay {
                    HStack(spacing: 9) {
                        ForEach(0..<9, id: \.self) { _ in
                            Rectangle().fill(stripe.opacity(0.7)).frame(width: 2.5)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .offset(x: 0, y: 0)
            // 늘어진 끝자락
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 11, height: 26)
                .overlay(alignment: .bottom) {
                    HStack(spacing: 1.5) {
                        ForEach(0..<3, id: \.self) { _ in Rectangle().fill(color).frame(width: 2, height: 5) }
                    }
                    .offset(y: 5)
                }
                .rotationEffect(.degrees(-10), anchor: .top)
                .offset(x: 82, y: 7)
        }
        .frame(width: 104, height: 46, alignment: .topLeading)
    }
}

/// 사서 안경 — 두 눈 위에 동그란 테
private struct GlassesDecor: View {
    var body: some View {
        Canvas { ctx, size in
            let ink = Color(hex: 0x3A2A1E)
            let r: CGFloat = 8
            let left = CGPoint(x: size.width / 2 - 12, y: size.height / 2)
            let right = CGPoint(x: size.width / 2 + 12, y: size.height / 2)
            for c in [left, right] {
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.18)))
                ctx.stroke(Path(ellipseIn: rect), with: .color(ink), lineWidth: 1.8)
            }
            var p = Path()
            p.move(to: CGPoint(x: left.x + r, y: left.y - 1))
            p.addQuadCurve(to: CGPoint(x: right.x - r, y: right.y - 1), control: CGPoint(x: size.width / 2, y: left.y - 4))
            p.move(to: CGPoint(x: left.x - r, y: left.y - 1)); p.addLine(to: CGPoint(x: 1, y: left.y - 3))
            p.move(to: CGPoint(x: right.x + r, y: right.y - 1)); p.addLine(to: CGPoint(x: size.width - 1, y: right.y - 3))
            ctx.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
        .allowsHitTesting(false)
    }
}
