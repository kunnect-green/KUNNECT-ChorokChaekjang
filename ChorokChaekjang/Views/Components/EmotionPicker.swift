import SwiftUI

/// 마음 고르기 — 처음엔 선반에 책 네 권(햇빛·잎·흙·비)만 서 있어요.
/// 한 권을 고르면 그 책이 앞으로 나와 펼쳐지고, 책 속 마음 네 개가 책갈피로 솟아올라요. 책갈피 하나를 고르면 끝.
/// '다른 책 고르기'를 누르면 책을 덮고 선반으로 돌아가요.
/// (16장을 한꺼번에 늘어놓지 않고 두 번에 나눠, 고르는 부담을 줄였어요. 좋고 나쁨의 순서는 두지 않아요.)
struct EmotionPicker: View {
    @Binding var selection: Emotion?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openGroup: EmotionGroup?
    @Namespace private var shelf

    init(selection: Binding<Emotion?>) {
        _selection = selection
        // 이미 고른 마음이 있으면 그 책을 펼친 채로 시작해요. (뒤로 왔을 때)
        _openGroup = State(initialValue: selection.wrappedValue?.group)
    }

    private var motion: Animation {
        reduceMotion ? Motion.reduced : .spring(response: 0.5, dampingFraction: 0.84)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let group = openGroup {
                OpenBook(group: group, selection: $selection, namespace: shelf) {
                    withAnimation(motion) { openGroup = nil }
                }
            } else {
                bookshelf
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: openGroup)
    }

    // MARK: 선반

    /// 책마다 키를 조금씩 달리해 진짜 책장처럼 보이게 해요.
    private static let heights: [EmotionGroup: CGFloat] = [.sun: 134, .leaf: 124, .soil: 138, .rain: 128]

    private var bookshelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("마음이 머문 책을 골라 주세요")
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(EmotionGroup.allCases) { group in
                        Button {
                            withAnimation(motion) { openGroup = group }
                        } label: {
                            BookCover(group: group, chosen: selection?.group == group)
                                .matchedGeometryEffect(id: group, in: shelf)
                                .frame(height: Self.heights[group] ?? 130)
                        }
                        .buttonStyle(PressableStyle(scale: 0.95))
                        .accessibilityLabel("\(group.label) 책")
                        .accessibilityHint(group.emotions.map(\.label).joined(separator: ", "))
                    }
                }
                .padding(.horizontal, 8)
                ShelfPlank()
            }
        }
    }
}

// MARK: - 책 표지 (선반에 꽂힌 모습)

private struct BookCover: View {
    let group: EmotionGroup
    /// 이 책에서 이미 고른 마음이 있으면 책갈피 끝이 살짝 보여요.
    var chosen: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(group.ink)
            // 왼쪽 책등 그늘
            HStack(spacing: 0) {
                Rectangle().fill(Color.black.opacity(0.16)).frame(width: 7)
                Spacer(minLength: 0)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            VStack(spacing: 8) {
                Image(systemName: group.symbol)
                    .font(.title3)
                    .foregroundStyle(Color.white.opacity(0.92))
                Text(group.label)
                    .font(.callout.weight(.bold))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Palette.paper, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .padding(.leading, 4)
        }
        .overlay(alignment: .top) {
            if chosen {
                BookmarkShape()
                    .fill(Palette.accent)
                    .frame(width: 12, height: 22)
                    .offset(x: 14, y: -12)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 펼친 책과 책갈피

private struct OpenBook: View {
    let group: EmotionGroup
    @Binding var selection: Emotion?
    let namespace: Namespace.ID
    var onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 책갈피가 책 속에서 솟아올랐는지
    @State private var risen = false

    /// 책갈피가 부채처럼 살짝 벌어지는 각도
    private static let fan: [Double] = [-5, -1.5, 1.5, 5]

    private var spring: Animation {
        reduceMotion ? Motion.reduced : .spring(response: 0.42, dampingFraction: 0.72)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // 책갈피는 책 뒤에 꽂혀 있어서, 아래 46pt는 책에 가려져요.
            VStack(spacing: -46) {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(group.emotions.enumerated()), id: \.element) { index, emotion in
                        let selected = selection == emotion
                        Button {
                            selection = emotion
                        } label: {
                            Bookmark(emotion: emotion, selected: selected)
                        }
                        .buttonStyle(PressableStyle(scale: 0.96))
                        .offset(y: risen ? (selected ? -18 : 0) : 66)
                        .rotationEffect(.degrees(risen ? Self.fan[index % Self.fan.count] : 0), anchor: .bottom)
                        .animation(spring, value: selected)
                        .animation(spring.delay(Double(index) * 0.06), value: risen)
                        .accessibilityLabel("\(emotion.label), \(group.label)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20)
                .zIndex(0)

                BookSpread(group: group, selected: selection?.group == group ? selection : nil)
                    .matchedGeometryEffect(id: group, in: namespace)
                    .frame(height: 112)
                    .zIndex(1)
            }

            Button(action: onClose) {
                Label("다른 책 고르기", systemImage: "chevron.left")
            }
            .buttonStyle(QuietButtonStyle())
            .padding(.leading, -8)
        }
        .onAppear {
            guard !risen else { return }
            if reduceMotion {
                risen = true
            } else {
                Task { @MainActor in
                    // 책이 펼쳐진 뒤에 책갈피가 솟아요.
                    try? await Task.sleep(for: .milliseconds(220))
                    risen = true
                }
            }
        }
    }
}

/// 펼친 책 — 표지 위에 종이 두 쪽. 왼쪽엔 책 이름, 오른쪽엔 고른 책갈피
private struct BookSpread: View {
    let group: EmotionGroup
    var selected: Emotion?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(group.ink)
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: group.symbol)
                        .font(.headline)
                        .foregroundStyle(group.ink)
                    Text("\(group.label)의 책")
                        .font(Typo.headline)
                        .foregroundStyle(Palette.text)
                    Text(group.emotions.map(\.label).joined(separator: " · "))
                        .font(Typo.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    if let selected {
                        Text("고른 책갈피")
                            .font(Typo.label)
                            .foregroundStyle(Palette.textSecondary)
                        Text(selected.label)
                            .font(Typo.title)
                            .foregroundStyle(Palette.text)
                            .contentTransition(.opacity)
                    } else {
                        Text("책갈피를\n하나 골라 주세요")
                            .font(Typo.caption)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            .background {
                // 종이 두 쪽과 가운데 접힌 그늘
                ZStack {
                    Palette.paper
                    LinearGradient(colors: [.clear, Color.black.opacity(0.10), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: 26)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .padding(.horizontal, 6)
            .padding(.top, 5)
            .padding(.bottom, 9)
        }
        .accessibilityElement(children: .combine)
    }
}

/// 책갈피 한 장 — 위 끝이 제비꼬리 모양으로 파여 있어요.
private struct Bookmark: View {
    let emotion: Emotion
    var selected: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text(emotion.label)
                .font(.callout.weight(selected ? .bold : .semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, 20)
            Image(systemName: "checkmark")
                .font(.caption.weight(.bold))
                .foregroundStyle(emotion.group.ink)
                .opacity(selected ? 1 : 0)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .frame(height: 116)
        .background(BookmarkShape().fill(emotion.group.wash))
        .overlay(BookmarkShape().stroke(emotion.group.ink, lineWidth: selected ? 2.5 : 1.2))
        .contentShape(BookmarkShape())
    }
}

/// 위 끝이 V자로 파인 책갈피 모양
struct BookmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let notch = min(rect.width * 0.28, 12)
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY + notch))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

extension EmotionGroup {
    /// 책 표지의 그림
    var symbol: String {
        switch self {
        case .sun: return "sun.max.fill"
        case .leaf: return "leaf.fill"
        case .soil: return "mountain.2.fill"
        case .rain: return "cloud.rain.fill"
        }
    }
}

/// 감정 낱말과 색 점 (책을 펼쳤을 때, 편지의 색 흐름에서)
struct EmotionTag: View {
    let emotion: Emotion

    var body: some View {
        HStack(spacing: 6) {
            Rectangle().fill(emotion.group.ink).frame(width: 10, height: 10)
            Text(emotion.label)
                .font(.callout.weight(.semibold))
                .foregroundStyle(Palette.text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("고른 마음, \(emotion.label)")
    }
}

/// 책등 — 한 칸에 하나. 그 주에 고른 감정 카드의 색이에요.
struct Spines: View {
    let emotions: [Emotion]
    var spineWidth: CGFloat = 16
    var height: CGFloat = 96

    var body: some View {
        HStack(alignment: .bottom, spacing: 1) {
            ForEach(Array(emotions.enumerated()), id: \.offset) { index, emotion in
                Rectangle()
                    .fill(emotion.group.ink)
                    .frame(width: spineWidth, height: height - CGFloat((index * 7) % 11))
                    .overlay(alignment: .top) {
                        Rectangle().fill(Color.white.opacity(0.28)).frame(height: 3).padding(.top, 10)
                    }
            }
        }
        .accessibilityHidden(true)
    }
}
