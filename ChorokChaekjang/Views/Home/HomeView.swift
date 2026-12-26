import SwiftUI
import SwiftData

/// 홈 — 앱을 열면 핵심 경험이 바로 보이게 (specs/007, 대표님 피드백 1·3)
///   창가의 식물: 지금 상황에 맞는 말을 건네고, 누르면 매번 다른 표정으로 반응해요
///   큰 버튼 하나: '○○ 들여다보기' — 식물 기록과 마음돌봄을 한 흐름으로. 언제든 (주 단위 제한 없음)
///   식물과 1분 쉬어 가기: 보상 없는 짧은 마음돌봄
///   권 배너 + 한 권의 길: 들여다본 순간이 한 칸, 네 칸이 한 권 + 끝에 맡겨 둔 편지
/// 연속 일수·놓친 주·씨앗 같은 반복 방문 장치는 없어요.
struct HomeView: View {
    @Bindable var plant: Plant

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Entry.date) private var entries: [Entry]
    @Query private var letters: [Letter]
    @Query private var books: [Book]
    /// 시연 모드에서 날짜를 건너뛰면 화면을 다시 그려요.
    @AppStorage(AppClock.offsetKey) private var clockOffset = 0.0
    @AppStorage(Pace.key) private var pace = Pace.standard.rawValue

    @State private var showLookIn = false
    @State private var openedLetter: Letter?
    @State private var showWrite = false
    @State private var showHelp = false
    @State private var route: [HomeRoute] = []
    /// 책 화면이 누른 버튼(권 배너 / 칸 말풍선)에서 커지며 열려요.
    @Namespace private var bookZoom

    /// '식물과 1분 쉬어 가기'
    @State private var showCare = false
    /// 앱으로 돌아올 때마다 '지금'을 새로 읽어요.
    @State private var refreshedAt = Date.now

    private var now: Date { AppClock.now }
    private var today: Today {
        Today(plant: plant, entries: entries, letters: letters, books: books, now: now)
    }

    var body: some View {
        let today = today
        let path = BookPath(plant: plant, today: today, books: books, entries: entries, now: now)
        NavigationStack(path: $route) {
            ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header(path, today)
                        .padding(.bottom, 16)
                    if plant.isTogether {
                        // 편지가 왔으면 편지가 먼저, 아니면 들여다보기 큰 버튼 하나.
                        if case .arrived(let letter) = path.letter {
                            Button(letter.openedAt == nil ? "편지 열기" : "편지 이어서 읽기") { openedLetter = letter }
                                .buttonStyle(PrimaryButtonStyle())
                        } else {
                            lookInButton
                        }
                        Button { showCare = true } label: {
                            Label(Copy.careBoardTitle, systemImage: "wind")
                        }
                        .buttonStyle(QuietButtonStyle(color: Palette.brand))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 6)
                        .padding(.bottom, 18)
                        BookBanner(path: path, onOpenBook: openBook(path, from: BookZoom.banner), zoomNamespace: bookZoom)
                            .padding(.bottom, 6)
                        BookPathView(path: path, plantName: plant.name,
                                     covered: showLookIn || openedLetter != nil || showWrite,
                                     onStart: { showLookIn = true },
                                     onOpenLetter: { openedLetter = $0 },
                                     onWriteLetter: { showWrite = true },
                                     onOpenBook: { openBook(path, from: BookZoom.path)?() },
                                     onReveal: { id in
                                         withAnimation(Motion.fluid(reduceMotion)) { scroller.scrollTo(id, anchor: .center) }
                                     },
                                     zoomNamespace: bookZoom)
                            .padding(.top, 12)
                            .padding(.bottom, 18)
                    } else {
                        farewellHero(today)
                            .padding(.bottom, 30)
                    }
                    Rule()
                    // 이야기할 수 있는 곳(상담 전화)이 있는 화면이 열려요. 설정에도 '도움받을 곳'으로 있어요. (헌법 VII)
                    Button(Copy.helpLink) { showHelp = true }
                        .buttonStyle(QuietButtonStyle(color: Palette.brand))
                        .padding(.leading, -8)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(PaperBackground())
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(value: HomeRoute.settings) {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("설정")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: HomeRoute.self) { destination in
                switch destination {
                case .settings: SettingsView(plant: plant)
                case .book(let number, let source):
                    BookView(plant: plant, bookNumber: number)
                        .bookZoomDestination(source, in: bookZoom)
                }
            }
        }
        .fullScreenCover(isPresented: $showLookIn) {
            LookInFlow(plant: plant, ghost: today.latestEntry?.photoData ?? lastPhoto, weekIndex: entries.count)
        }
        .fullScreenCover(item: $openedLetter) { letter in
            LetterFlow(plant: plant, letter: letter)
        }
        .fullScreenCover(isPresented: $showWrite) {
            LetterWriteView(plant: plant, first: letters.isEmpty, bookNumber: books.map(\.number).max() ?? 1) {
                showWrite = false
            }
        }
        .sheet(isPresented: $showHelp) { HelpView() }
        .sheet(isPresented: $showCare) {
            CareBoardView()
        }
        .onChange(of: router.openLookIn, initial: true) { _, open in
            guard open else { return }
            router.openLookIn = false
            if plant.isTogether, today.arrivedLetter == nil { showLookIn = true }
        }
        .onChange(of: router.openLetter, initial: true) { _, open in
            guard open else { return }
            router.openLetter = false
            if let letter = today.arrivedLetter { openedLetter = letter }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshedAt = .now }
        }
    }

    // MARK: 큰 버튼 — 들여다보기

    /// 식물 기록과 마음돌봄을 한 번에. 언제 눌러도 한 칸이 돼요.
    private var lookInButton: some View {
        Button { showLookIn = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "camera.fill")
                    .font(.title3)
                    .foregroundStyle(Palette.primary)
                    .frame(width: 50, height: 50)
                    .background(Palette.onPrimary, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(Copy.lookInButton(plant.name))
                        .font(Typo.title)
                        .tracking(Tracking.title)
                        .foregroundStyle(Palette.onPrimary)
                    Text(Copy.lookInButtonDetail)
                        .font(Typo.caption)
                        .foregroundStyle(Palette.onPrimary.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Palette.onPrimary.opacity(0.8))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(ChunkyButtonStyle(face: Palette.primary, edge: Palette.primaryEdge, cornerRadius: 20, depth: 5))
        .accessibilityLabel(Copy.lookInButton(plant.name))
        .accessibilityHint(Copy.lookInButtonDetail)
    }

    /// 지금 권에 칸이 하나라도 있으면 그 권을 펼쳐요. (아직 없는 새 권은 펼칠 것이 없어요)
    private func openBook(_ path: BookPath, from source: String) -> (() -> Void)? {
        guard books.contains(where: { $0.number == path.bookNumber }) else { return nil }
        return { route.append(.book(path.bookNumber, zoom: source)) }
    }

    /// 가장 최근에 찍은 사진 (마지막 칸에 사진이 없을 때 겹쳐보기에 써요)
    private var lastPhoto: Data? {
        entries.last { $0.photoData != nil }?.photoData
    }

    // MARK: 머리 — 큰 날짜와 날씨 창
    /// 왼쪽 위에 날짜·요일을 두 줄로 크게, 오른쪽에 창문. 창밖 날씨는 가장 최근에 고른 마음의 책을 따라 바뀌고,
    /// 식물은 그 창가에 앉아 같은 마음을 비추는 표정으로 왼쪽에 말을 건네요.
    @ViewBuilder
    private func header(_ path: BookPath, _ today: Today) -> some View {
        let group = today.latestEntry?.emotion.group
        let plantView = TalkingPlant(line: path.plantLine, stage: 2, size: 178,
                                     bubble: dynamicTypeSize.isAccessibilitySize ? .top : .leading,
                                     mood: group?.plantMood, weather: SkyWeather(group))
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) {
                dateBlock
                plantView
            }
        } else {
            ZStack(alignment: .topLeading) {
                plantView
                    .frame(maxWidth: .infinity, alignment: .trailing)
                dateBlock
            }
        }
    }

    private var dateBlock: some View {
        let ko = Locale(identifier: "ko_KR")
        return VStack(alignment: .leading, spacing: 0) {
            Text(now.formatted(.dateTime.locale(ko).month().day()))
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(Palette.text)
            Text(now.formatted(.dateTime.locale(ko).weekday(.wide)))
                .font(.system(.title2, design: .rounded, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
            if clockOffset != 0 {
                Text("시연 날짜")
                    .font(Typo.label)
                    .foregroundStyle(Palette.accent)
                    .padding(.top, 2)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .id(refreshedAt)
    }

    // MARK: 식물이 떠난 뒤
    /// 식물과 헤어진 뒤에는 길 대신, 함께 보낸 시간이 책장에 그대로 있다는 것만 조용히 보여 줘요.
    private func farewellHero(_ today: Today) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Question("\(Josa.attach(plant.name, "과", "와")) 보낸 시간은\n책장에 그대로 있어요")
            HStack(alignment: .bottom, spacing: 18) {
                PhotoPrint(data: today.latestEntry?.photoData ?? lastPhoto,
                           id: today.latestEntry?.persistentModelID ?? AnyHashable("none"),
                           width: 208, fallback: today.latestEntry?.emotion.group.wash ?? Palette.surfaceSunken, tilt: -2)
                if let entry = today.latestEntry {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionLabel("마지막 사진")
                        Text(DateText.short(entry.date))
                            .font(Typo.body)
                            .foregroundStyle(Palette.text)
                        EmotionTag(emotion: entry.emotion)
                    }
                    .padding(.bottom, 10)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8)
            .accessibilityElement(children: .combine)
        }
    }
}

enum HomeRoute: Hashable {
    case settings
    /// 권 번호와, 책 화면이 커져 나올 버튼
    case book(Int, zoom: String)
}
