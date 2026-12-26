import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppLock.self) private var lock
    @Query private var plants: [Plant]
    /// 인트로는 하루에 한 번만 보여요. 같은 날 다시 켜면 바로 홈으로 들어가요.
    @State private var showSplash = SplashGate.shouldShowToday()

    var body: some View {
        ZStack {
            PaperBackground()

            if let plant = plants.first {
                MainTabView(plant: plant)
            } else {
                OnboardingView()
            }

            if lock.isLocked || (lock.isEnabled && scenePhase != .active) {
                LockView()
                    .transition(.opacity)
            }

            if showSplash {
                SplashView {
                    withAnimation(.easeInOut(duration: 0.4)) { showSplash = false }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: lock.isLocked)
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task {
                    await AppSync.refresh(context: context)
                    if lock.isLocked { await lock.unlock() }
                }
            case .background:
                lock.lockIfNeeded()
            default:
                break
            }
        }
        .task {
            #if DEBUG
            await DemoMode.seedIfRequested(context: context)
            #endif
            if lock.isLocked { await lock.unlock() }
        }
    }
}

/// 인트로를 오늘 이미 봤는지 기억해요.
enum SplashGate {
    private static let key = "splash.lastShownDay"

    /// 오늘 처음이면 true를 돌려주고, 오늘 본 것으로 적어 둬요.
    static func shouldShowToday(now: Date = .now) -> Bool {
        let today = Calendar.current.startOfDay(for: now).timeIntervalSince1970
        let defaults = UserDefaults.standard
        if defaults.double(forKey: key) == today { return false }
        defaults.set(today, forKey: key)
        return true
    }
}

/// 화면은 탭 두 개(홈, 책장)로 끝내요. 설정은 홈 오른쪽 위에 있어요.
struct MainTabView: View {
    let plant: Plant

    var body: some View {
        TabView {
            HomeView(plant: plant)
                .tabItem { Label("홈", systemImage: "leaf") }
            ShelfView(plant: plant)
                .tabItem { Label("책장", systemImage: "books.vertical") }
        }
    }
}

struct LockView: View {
    @Environment(AppLock.self) private var lock

    var body: some View {
        ZStack {
            PaperBackground()
            VStack(spacing: 20) {
                PlantArtView(stage: 2, water: .fine, sway: true)
                    .frame(width: 140, height: 140)
                Text("초록책장")
                    .font(Typo.title).tracking(Tracking.title)
                    .foregroundStyle(Palette.text)
                Text("책장은 나만 볼 수 있어요")
                    .font(Typo.body)
                    .foregroundStyle(Palette.textSecondary)
                if lock.isLocked {
                    Button {
                        Task { await lock.unlock() }
                    } label: {
                        Label("잠금 풀기", systemImage: "faceid")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: 240)
                    .padding(.top, 8)
                }
            }
            .padding(32)
        }
    }
}
