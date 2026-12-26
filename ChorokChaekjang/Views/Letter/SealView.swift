import SwiftUI

/// 봉인 — 편지가 화분 속으로 들어가고, 식물이 맡아 둬요.
struct SealView: View {
    let plantName: String
    let arrivesAt: Date

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tucked = false
    @State private var showText = false
    @State private var reaction: PlantArtView.Reaction?

    var body: some View {
        VStack(spacing: 28) {
            ZStack {
                PlantArtView(stage: 2, water: .fine, sway: true, reaction: reaction)
                    .frame(width: 200, height: 200)
                Envelope()
                    .frame(width: 96)
                    .rotationEffect(.degrees(tucked ? 8 : -6))
                    .scaleEffect(tucked ? 0.3 : 1)
                    .offset(y: tucked ? 52 : -128)
                    .opacity(tucked ? 0 : 1)
            }
            .frame(height: 270, alignment: .bottom)
            .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text(Copy.keeping(plantName))
                    .font(Typo.display)
                    .tracking(Tracking.display)
                    .foregroundStyle(Palette.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(DateText.short(arrivesAt))에 가져올게요.\n그사이 들여다보기를 쉬어도 편지는 와요.")
                    .font(Typo.body)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
            .opacity(showText ? 1 : 0)
            .offset(y: showText || reduceMotion ? 0 : 10)
        }
        .frame(maxWidth: .infinity)
        .task {
            if reduceMotion {
                tucked = true
                withAnimation(Motion.reduced) { showText = true }
                return
            }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeIn(duration: 0.7)) { tucked = true }
            try? await Task.sleep(for: .milliseconds(650))
            reaction = PlantArtView.Reaction(kind: .cheer)
            withAnimation(Motion.standard) { showText = true }
        }
    }
}
