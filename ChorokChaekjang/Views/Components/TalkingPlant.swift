import SwiftUI

// MARK: - 말하는 식물

/// 식물 + 말풍선 — 듀오링고 캐릭터가 말풍선으로 말을 건네는 구조를 옮겼어요.
/// - 처음 보일 때 `line`을 한 자씩 말해요. 말하는 동안 입 모양이 한글 모음을 따라가요.
/// - 누르면 반응에 맞는 짧은 말을 하고, 잠시 뒤 `line`으로 조용히 돌아가요.
/// - 꾹 누르면 "포근하다…" 같은 말을 하고, 손을 떼면 돌아가요.
/// - 말풍선 꼬리는 식물(또는 창)에 바로 닿아요. 그림 틀의 빈 곳만큼 간격을 줄였어요.
struct TalkingPlant: View {
    /// 말풍선이 놓이는 쪽 — trailing: 식물 오른쪽, leading: 식물 왼쪽, top: 식물 위
    enum BubbleSide { case trailing, leading, top }

    /// 지금 상황에서 하는 말 (바뀌면 다시 말해요)
    var line: String
    var stage: Int = 2
    var water: WaterState = .fine
    var size: CGFloat = 120
    var bubble: BubbleSide = .trailing
    var mood: PlantArtView.Mood? = nil
    var cue: PlantCue? = nil
    var bubbleWidth: CGFloat? = nil
    /// 있으면 식물을 날씨 창 안 창턱에 앉혀요. (size는 창의 너비)
    var weather: SkyWeather? = nil

    @State private var speech: PlantSpeech
    @State private var revertTask: Task<Void, Never>?

    init(line: String, stage: Int = 2, water: WaterState = .fine, size: CGFloat = 120,
         bubble: BubbleSide = .trailing, mood: PlantArtView.Mood? = nil, cue: PlantCue? = nil,
         bubbleWidth: CGFloat? = nil, weather: SkyWeather? = nil) {
        self.line = line
        self.stage = stage
        self.water = water
        self.size = size
        self.bubble = bubble
        self.mood = mood
        self.cue = cue
        self.bubbleWidth = bubbleWidth
        self.weather = weather
        _speech = State(initialValue: PlantSpeech(line, start: .now + 0.35))
    }

    var body: some View {
        Group {
            switch bubble {
            case .trailing:
                // 그림 틀 양옆의 빈 곳(잎이 닿지 않는 곳)만큼 말풍선을 당겨 붙여요.
                HStack(alignment: .center, spacing: weather == nil ? -size * 0.14 : -2) {
                    plant
                    SpeechBubble(speech: speech, tail: .leading)
                        .frame(maxWidth: bubbleWidth ?? .infinity, alignment: .leading)
                }
            case .leading:
                if weather != nil {
                    // 창가의 식물 바로 옆 — 말풍선이 창 안쪽까지 들어와서 꼬리가 옆으로 뻗은 잎 끝에 닿아요.
                    // 말이 길어져 줄이 늘어도 꼬리는 늘 잎 높이에 있어요.
                    HStack(alignment: .plantTalk, spacing: -WindowLayout.talkInset(size)) {
                        SpeechBubble(speech: speech, tail: .trailing, tailAt: 0.5)
                            .frame(maxWidth: bubbleWidth ?? .infinity, alignment: .trailing)
                            .alignmentGuide(.plantTalk) { $0[VerticalAlignment.center] }
                            .zIndex(1)
                        plant
                            .alignmentGuide(.plantTalk) { _ in WindowLayout.talkY(size) }
                    }
                } else {
                    HStack(alignment: .bottom, spacing: -size * 0.14) {
                        SpeechBubble(speech: speech, tail: .trailing, tailAt: 0.62)
                            .frame(maxWidth: bubbleWidth ?? .infinity, alignment: .trailing)
                            .padding(.bottom, size * 0.2)
                        plant
                    }
                }
            case .top:
                VStack(alignment: .leading, spacing: 0) {
                    SpeechBubble(speech: speech, tail: .bottom, tailAt: min(size * 0.5 / max(bubbleWidth ?? 240, 1), 0.5))
                        .frame(maxWidth: bubbleWidth ?? .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .zIndex(1)
                    // 그림 틀 위쪽의 빈 곳만큼 식물을 끌어올려, 꼬리가 잎 끝에 닿게 해요.
                    plant
                        .padding(.top, weather == nil ? -size * PlantArtView.emptyTopFraction(stage: stage) + 2 : 2)
                }
            }
        }
        .onAppear { speak(line, delay: 0.35) }
        .onChange(of: line) { _, new in speak(new, delay: 0.1) }
        .onDisappear { revertTask?.cancel() }
    }

    @ViewBuilder
    private var plant: some View {
        if let weather {
            WeatherWindow(weather: weather) { plantArt(size: WindowLayout.plantSize(size)) }
                .frame(width: size, height: size * WindowLayout.heightRatio)
        } else {
            plantArt(size: size)
        }
    }

    private func plantArt(size: CGFloat) -> some View {
        InteractivePlantView(stage: stage, water: water, cue: cue, mood: mood, speech: speech,
                             onReact: { kind in
                                 say(PlantTalk.tap(kind), returnAfter: 2.4)
                             },
                             onHold: { holding in
                                 if holding {
                                     say(PlantTalk.held.randomElement() ?? "", returnAfter: nil)
                                 } else {
                                     returnToLine(after: 1.2)
                                 }
                             })
            .frame(width: size, height: size)
    }

    /// 지금 상황의 말을 처음부터 다시 해요.
    private func speak(_ text: String, delay: Double) {
        revertTask?.cancel()
        setSpeech(PlantSpeech(text, start: .now + delay))
    }

    /// 말이 바뀔 때 말풍선 크기는 바로 바꿔요. (반응 애니메이션 안에서 바뀌면 줄어드는 말풍선 밖으로
    /// 앞의 말이 흐릿하게 비쳐 보여서, 말풍선만큼은 애니메이션 없이 바꾸고 글자는 한 자씩 다시 나와요)
    private func setSpeech(_ next: PlantSpeech) {
        withTransaction(Transaction(animation: nil)) { speech = next }
    }

    /// 짧은 말을 하고, returnAfter초 뒤에 원래 말로 조용히 돌아가요. (반응의 표정이 먼저 보이게 0.25초 늦게 말해요)
    private func say(_ text: String, returnAfter: Double?) {
        revertTask?.cancel()
        let next = PlantSpeech(text, start: .now + 0.25)
        setSpeech(next)
        if let returnAfter {
            returnToLine(after: 0.25 + next.duration + returnAfter)
        }
    }

    private func returnToLine(after seconds: Double) {
        revertTask?.cancel()
        let current = line
        revertTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            setSpeech(.silent(current))
        }
    }
}

extension VerticalAlignment {
    private enum PlantTalkLine: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat { d[VerticalAlignment.center] }
    }
    /// 말풍선 꼬리와 식물의 잎 끝을 같은 높이에 맞추는 줄
    static let plantTalk = VerticalAlignment(PlantTalkLine.self)
}

// MARK: - 말풍선

/// 말풍선 — 글자가 한 자씩 나와요. 아직 안 나온 글자도 자리는 차지해서 말풍선 크기가 흔들리지 않아요.
struct SpeechBubble: View {
    let speech: PlantSpeech
    /// 꼬리가 붙는 쪽 (식물이 있는 쪽)
    var tail: Edge = .leading
    /// 꼬리 위치 (0...1, 아래 꼬리일 때 왼쪽에서부터)
    var tailAt: CGFloat = 0.5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var finished = false

    private let tailSize: CGFloat = 9

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: finished || reduceMotion)) { context in
            let count = (finished || reduceMotion) ? speech.text.count : speech.revealedCount(at: context.date)
            Text(revealed(count))
                .font(.callout.weight(.medium))
                .foregroundStyle(Palette.text)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 12 + (tail == .leading ? tailSize : 0))
        .padding(.trailing, 12 + (tail == .trailing ? tailSize : 0))
        .padding(.top, 9)
        .padding(.bottom, 9 + (tail == .bottom ? tailSize : 0))
        .background {
            BubbleShape(tail: tail, tailAt: tailAt, tailSize: tailSize)
                .fill(Palette.surface)
            BubbleShape(tail: tail, tailAt: tailAt, tailSize: tailSize)
                .stroke(Palette.line, lineWidth: 1.5)
        }
        .task(id: speech.id) {
            finished = false
            let remaining = speech.start.timeIntervalSinceNow + speech.duration
            if remaining > 0 { try? await Task.sleep(for: .seconds(remaining)) }
            guard !Task.isCancelled else { return }
            finished = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(speech.text)
    }

    /// 앞의 count글자만 보이고 나머지는 투명하게
    private func revealed(_ count: Int) -> AttributedString {
        var text = AttributedString(speech.text)
        let total = speech.text.count
        guard count < total else { return text }
        let start = text.index(text.startIndex, offsetByCharacters: max(count, 0))
        text[start..<text.endIndex].foregroundColor = .clear
        return text
    }
}

/// 꼬리 달린 말풍선 모양 — 둥근 네모에 꼬리를 한 선으로 이어 그려서, 테두리에 이음매가 없어요.
struct BubbleShape: Shape {
    var tail: Edge
    var tailAt: CGFloat = 0.5
    var tailSize: CGFloat = 9
    var radius: CGFloat = 14

    func path(in rect: CGRect) -> Path {
        var b = rect
        if tail == .leading { b.origin.x += tailSize; b.size.width -= tailSize }
        if tail == .trailing { b.size.width -= tailSize }
        if tail == .bottom { b.size.height -= tailSize }
        if tail == .top { b.origin.y += tailSize; b.size.height -= tailSize }
        let r = min(radius, b.height / 2, b.width / 2)
        var p = Path()
        p.move(to: CGPoint(x: b.minX + r, y: b.minY))
        if tail == .top {
            let tx = min(max(b.minX + b.width * tailAt, b.minX + r + tailSize), b.maxX - r - tailSize)
            p.addLine(to: CGPoint(x: tx - tailSize * 0.8, y: b.minY))
            p.addLine(to: CGPoint(x: tx, y: rect.minY))
            p.addLine(to: CGPoint(x: tx + tailSize * 0.8, y: b.minY))
        }
        p.addLine(to: CGPoint(x: b.maxX - r, y: b.minY))
        p.addArc(tangent1End: CGPoint(x: b.maxX, y: b.minY), tangent2End: CGPoint(x: b.maxX, y: b.minY + r), radius: r)
        if tail == .trailing {
            let ty = min(max(b.minY + b.height * tailAt, b.minY + r * 0.6 + tailSize * 0.7), b.maxY - r * 0.6 - tailSize * 0.7)
            p.addLine(to: CGPoint(x: b.maxX, y: ty - tailSize * 0.7))
            p.addLine(to: CGPoint(x: rect.maxX, y: ty + tailSize * 0.1))
            p.addLine(to: CGPoint(x: b.maxX, y: ty + tailSize * 0.7))
        }
        p.addLine(to: CGPoint(x: b.maxX, y: b.maxY - r))
        p.addArc(tangent1End: CGPoint(x: b.maxX, y: b.maxY), tangent2End: CGPoint(x: b.maxX - r, y: b.maxY), radius: r)
        if tail == .bottom {
            let tx = min(max(b.minX + b.width * tailAt, b.minX + r + tailSize), b.maxX - r - tailSize)
            p.addLine(to: CGPoint(x: tx + tailSize * 0.7, y: b.maxY))
            p.addLine(to: CGPoint(x: tx - tailSize * 0.2, y: rect.maxY))
            p.addLine(to: CGPoint(x: tx - tailSize * 0.7, y: b.maxY))
        }
        p.addLine(to: CGPoint(x: b.minX + r, y: b.maxY))
        p.addArc(tangent1End: CGPoint(x: b.minX, y: b.maxY), tangent2End: CGPoint(x: b.minX, y: b.maxY - r), radius: r)
        if tail == .leading {
            let ty = min(max(b.minY + b.height * tailAt, b.minY + r * 0.6 + tailSize * 0.7), b.maxY - r * 0.6 - tailSize * 0.7)
            p.addLine(to: CGPoint(x: b.minX, y: ty + tailSize * 0.7))
            p.addLine(to: CGPoint(x: rect.minX, y: ty + tailSize * 0.1))
            p.addLine(to: CGPoint(x: b.minX, y: ty - tailSize * 0.7))
        }
        p.addLine(to: CGPoint(x: b.minX, y: b.minY + r))
        p.addArc(tangent1End: CGPoint(x: b.minX, y: b.minY), tangent2End: CGPoint(x: b.minX + r, y: b.minY), radius: r)
        p.closeSubpath()
        return p
    }
}

// MARK: - 마음 → 머무는 표정

extension EmotionGroup {
    /// 감정 카드의 색 그룹을 따라 비추는 식물의 표정
    var plantMood: PlantArtView.Mood {
        switch self {
        case .sun: .bright
        case .leaf: .content
        case .soil: .restful
        case .rain: .steady
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 24) {
        TalkingPlant(line: PlantTalk.weekly, size: 120)
        TalkingPlant(line: PlantTalk.askPlantMood, size: 90, bubble: .top, bubbleWidth: 240)
        TalkingPlant(line: PlantTalk.mirror(.tired), size: 96, mood: .restful)
    }
    .padding()
    .background(Palette.background)
}
