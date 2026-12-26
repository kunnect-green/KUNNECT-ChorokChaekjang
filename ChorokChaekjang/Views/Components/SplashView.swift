import SwiftUI

/// 앱을 켤 때 잠깐 보이는 첫 화면
/// 화분이 스르르 올라오고 → 잎이 피고 → 눈을 두 번 깜빡이고 → 활짝 웃은 뒤 앱으로 넘어가요.
/// 화면을 누르면 바로 넘어가요. '동작 줄이기'를 켠 사람에게는 움직임 없이 짧게 보여 줘요.
struct SplashView: View {
    var onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var intro = PlantArtView.Intro(pot: 0, bloom: 0, eyes: 1, beaming: false)
    @State private var showTitle = false
    @State private var finished = false

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 18) {
                PlantArtView(stage: 2, water: .fine, intro: intro)
                    .frame(width: 180, height: 180)

                VStack(spacing: 6) {
                    Text("초록책장")
                        .font(Typo.display)
                        .foregroundStyle(Palette.text)
                    Text("식물을 들여다보는 1분, 내 마음도 함께")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
                .opacity(showTitle ? 1 : 0)
                .offset(y: showTitle || reduceMotion ? 0 : 8)
            }
            .offset(y: -20)
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("초록책장, 식물을 들여다보는 1분, 내 마음도 함께")
        .task { await play() }
    }

    private func play() async {
        if reduceMotion {
            // 움직임 없이 다 핀 모습으로 잠깐 보여 줘요.
            withAnimation(.easeInOut(duration: 0.25)) {
                intro = PlantArtView.Intro(pot: 1, bloom: 1, eyes: 1, beaming: true)
                showTitle = true
            }
            await pause(1.2)
            finish()
            return
        }

        await pause(0.15)
        // ① 화분이 아래에서 스르르 (튀지 않고 아주 살짝만 넘쳤다 돌아오는 스프링)
        withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) { intro.pot = 1 }
        withAnimation(.easeOut(duration: 0.5).delay(0.15)) { showTitle = true }

        // ② 잎이 안쪽부터 차례로 펴져요 (잎마다의 지연은 PlantArtView 안에서)
        await pause(0.45)
        intro.bloom = 1

        // ③ 눈 깜빡 두 번
        await pause(0.85)
        for _ in 0..<2 {
            withAnimation(.easeIn(duration: 0.07)) { intro.eyes = 0.1 }
            await pause(0.09)
            withAnimation(.easeOut(duration: 0.1)) { intro.eyes = 1 }
            await pause(0.16)
        }

        // ④ 활짝 웃기
        await pause(0.15)
        withAnimation(.smooth(duration: 0.45)) { intro.beaming = true }

        await pause(0.9)
        finish()
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish()
    }
}

#Preview {
    SplashView {}
}
