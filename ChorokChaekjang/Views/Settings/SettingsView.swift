import SwiftUI
import SwiftData
import UserNotifications

/// 설정 — 알림 요일·시간, 데이터 내보내기, 시연 모드
struct SettingsView: View {
    @Bindable var plant: Plant

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query(sort: \Entry.date) private var entries: [Entry]
    @Query private var letters: [Letter]
    @Query private var books: [Book]

    @AppStorage(AppLock.enabledKey) private var lockEnabled = false
    @AppStorage(DemoMode.enabledKey) private var demoOn = false
    @AppStorage(AppClock.offsetKey) private var clockOffset = 0.0
    @AppStorage(Pace.key) private var pace = Pace.standard.rawValue

    @State private var authStatus: UNAuthorizationStatus = .notDetermined
    @State private var notifyTime = Date.now
    @State private var showHelp = false
    @State private var confirmErase = false
    @State private var confirmSample = false
    @State private var confirmFarewell = false
    @State private var farewell: Letter?
    @State private var exportItem: ExportFile?
    @State private var lockUnavailable = false
    @State private var isBusy = false

    /// 이 값이 바뀌면 알림 예약과 위젯을 다시 맞춰요.
    private var syncKey: String {
        "\(plant.name)|\(plant.notifyOn)|\(plant.notifyWeekday)|\(plant.notifyHour)|\(plant.notifyMinute)|\(pace)"
    }

    var body: some View {
        Form {
            plantSection
            notificationSection
            lockSection
            dataSection
            if plant.isTogether { farewellSection }
            demoSection
            aboutSection
        }
        .scrollContentBackground(.hidden)
        .background(PaperBackground())
        .navigationTitle("설정")
        .toolbar(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: SettingsRoute.self) { route in
            switch route {
            case .privacy: PrivacyPolicyView()
            }
        }
        .tint(Palette.brand)
        .task {
            authStatus = await Notifier.authorizationStatus()
            notifyTime = Cycle.calendar.date(bySettingHour: plant.notifyHour, minute: plant.notifyMinute,
                                             second: 0, of: .now) ?? .now
        }
        .onChange(of: notifyTime) { _, time in
            let comps = Cycle.calendar.dateComponents([.hour, .minute], from: time)
            plant.notifyHour = comps.hour ?? 13
            plant.notifyMinute = comps.minute ?? 0
        }
        .onChange(of: plant.notifyOn) { _, on in
            guard on else { return }
            Task {
                _ = await Notifier.requestAuthorization()
                authStatus = await Notifier.authorizationStatus()
            }
        }
        .task(id: syncKey) {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            try? context.save()
            await AppSync.refresh(context: context)
        }
        .sheet(isPresented: $showHelp) { HelpView() }
        .sheet(item: $exportItem) { file in ActivityView(items: file.urls) }
        .sheet(item: $farewell) { letter in FarewellView(plant: plant, letter: letter) }
        .alert("기기 암호가 설정되어 있지 않아요", isPresented: $lockUnavailable) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("잠금을 쓰려면 아이폰 설정에서 Face ID 또는 암호를 먼저 켜 주세요.")
        }
        .confirmationDialog("모든 기록을 지울까요?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("모두 지우기", role: .destructive) {
                Task { await AppSync.eraseEverything(context: context) }
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("식물, 사진, 편지, 책장이 이 기기에서 사라지고 되돌릴 수 없어요. 필요하면 먼저 내보내기를 해 주세요.")
        }
        .confirmationDialog("3주치 예시를 불러올까요?", isPresented: $confirmSample, titleVisibility: .visible) {
            Button("지금 기록을 지우고 불러오기", role: .destructive) {
                run { await DemoMode.loadSample(plant: plant, context: context) }
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("지금 있는 사진·편지·책장은 지워지고, 식물 '몰랑이'의 3주치 예시로 바뀌어요.")
        }
        .confirmationDialog("마지막 권을 닫을까요?", isPresented: $confirmFarewell, titleVisibility: .visible) {
            Button("마지막 권 닫기") { closeLastBook() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("\(Josa.attach(plant.name, "이", "가")) 떠났을 때 쓰는 기능이에요. 지금까지의 사진을 모은 마지막 편지를 받고, 책장은 그대로 남아요.")
        }
    }

    /// 버튼을 연달아 눌러도 한 번씩만 실행해요.
    private func run(_ work: @escaping () async -> Void) {
        guard !isBusy else { return }
        isBusy = true
        Task {
            await work()
            isBusy = false
        }
    }

    // MARK: 식물
    private var plantSection: some View {
        Section("식물") {
            LabeledContent("이름") {
                TextField("이름", text: $plant.name).multilineTextAlignment(.trailing)
            }
            LabeledContent("데려온 날", value: DateText.full(plant.createdAt))
            if !plant.isTogether, let leftAt = plant.leftAt {
                LabeledContent("떠난 날", value: DateText.full(leftAt))
            }
        }
    }

    // MARK: 알림
    private var notificationSection: some View {
        Section {
            Toggle("알림 받기", isOn: $plant.notifyOn)
            Picker("요일", selection: $plant.notifyWeekday) {
                ForEach([7, 1, 2, 3, 4, 5, 6], id: \.self) { day in
                    Text(DateText.weekday(day)).tag(day)
                }
            }
            .disabled(!plant.notifyOn)
            DatePicker("시간", selection: $notifyTime, displayedComponents: .hourAndMinute)
                .disabled(!plant.notifyOn)

            if authStatus == .denied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Label("아이폰 설정에서 알림이 꺼져 있어요. 켜러 가기", systemImage: "bell.slash")
                }
            }
        } header: {
            Text("알림")
        } footer: {
            Text("일주일에 한 번까지만, 그리고 편지가 도착한 날에 알려요. 지난 7일 안에 들여다봤다면 그 주에는 보내지 않고, 쉬어도 다시 보내거나 재촉하지 않아요.")
        }
    }

    // MARK: 잠금
    private var lockSection: some View {
        Section {
            Toggle("Face ID · 암호로 잠그기", isOn: $lockEnabled)
                .onChange(of: lockEnabled) { _, on in
                    if on, !AppLock.canUseLock() {
                        lockEnabled = false
                        lockUnavailable = true
                    }
                }
        } header: {
            Text("잠금")
        } footer: {
            Text("앱을 다시 열 때마다 잠금을 풀어야 기록이 보여요.")
        }
    }

    // MARK: 데이터
    private var dataSection: some View {
        Section {
            LabeledContent("책장", value: "\(books.count)권 · \(entries.count)칸")
            Button {
                exportItem = ExportFile.make(plant: plant, entries: entries, letters: letters, books: books)
            } label: {
                Label("내 기록 내보내기 (사진 포함)", systemImage: "square.and.arrow.up")
            }
            .disabled(entries.isEmpty)
            Button(role: .destructive) {
                confirmErase = true
            } label: {
                Label("모든 기록 지우기", systemImage: "trash")
            }
        } header: {
            Text("내 기록")
        } footer: {
            Text("사진·한 줄·편지는 이 아이폰 안에만 저장돼요. 기기를 바꾸기 전에 내보내기로 옮겨 둘 수 있어요.")
        }
    }

    // MARK: 마지막 권 닫기
    private var farewellSection: some View {
        Section {
            Button("마지막 권 닫기") { confirmFarewell = true }
        } footer: {
            Text("\(Josa.attach(plant.name, "이", "가")) 떠났을 때, 지금까지의 사진을 모은 마지막 편지를 받고 책장을 그대로 남겨요.")
        }
    }

    private func closeLastBook() {
        let now = AppClock.now
        Librarian.closeLastBook(plant: plant, context: context, now: now)
        let letter = Letter(number: 0, starter: "", body: FarewellView.text(plantName: plant.name, entries: entries),
                            writtenAt: now, arrivesAt: now, bookNumber: books.map(\.number).max() ?? 1)
        letter.isFarewell = true
        letter.openedAt = now
        letter.closedAt = now
        context.insert(letter)
        try? context.save()
        farewell = letter
        Task { await AppSync.refresh(context: context) }
    }

    // MARK: 시연·베타
    private var demoSection: some View {
        Section {
            Toggle("시연 모드", isOn: $demoOn)
            if demoOn {
                LabeledContent("앱의 오늘", value: DateText.short(Date.now.addingTimeInterval(clockOffset)))
                Button("하루 건너뛰기") { run { await DemoMode.skip(days: 1, context: context) } }
                Button("일주일 건너뛰기") { run { await DemoMode.skip(days: 7, context: context) } }
                Button("실제 오늘로 되돌리기") { run { await DemoMode.resetClock(context: context) } }
                    .disabled(clockOffset == 0)
                Button("3주치 예시 불러오기") { confirmSample = true }
                Picker("편지 주기", selection: $pace) {
                    ForEach(Pace.allCases) { Text($0.label).tag($0.rawValue) }
                }
            }
        } header: {
            Text("시연 · 베타테스트")
        } footer: {
            Text(demoOn
                 ? "예시를 불러온 뒤: 홈의 큰 버튼으로 들여다보기(4번째 칸) → 책 완성 → 일주일 건너뛰기 → 편지 도착 순서로 보여 줄 수 있어요. 편지 주기는 새로 맡기는 편지부터 적용돼요."
                 : "발표나 베타테스트에서 날짜를 앞당겨 편지 도착까지 보여 줄 때 켜요.")
        }
    }

    // MARK: 정보
    private var aboutSection: some View {
        Section("정보") {
            Button { showHelp = true } label: {
                Label("도움받을 곳", systemImage: "lifepreserver")
            }
            NavigationLink(value: SettingsRoute.privacy) {
                Label("개인정보 처리방침", systemImage: "hand.raised")
            }
            if let mail = URL(string: "mailto:\(AppInfo.supportEmail)?subject=%EC%B4%88%EB%A1%9D%EC%B1%85%EC%9E%A5%20%EB%AC%B8%EC%9D%98") {
                Link(destination: mail) {
                    Label("문의하기", systemImage: "envelope")
                }
            }
            LabeledContent("버전", value: AppInfo.version)
            Text("초록책장은 KU:NNECT가 (주)그린테라피와 함께, 2026 테크포임팩트 캠퍼스에서 만들었어요.")
                .font(Typo.caption).foregroundStyle(Palette.textSecondary)
        }
    }
}

/// 설정에서 들어가는 화면
enum SettingsRoute: Hashable {
    case privacy
}

// MARK: - 앱 정보
enum AppInfo {
    /// ⚠️ 배포 전에 실제 문의 메일로 바꿔 주세요.
    static let supportEmail = "chorokchaekjang@example.com"
    static var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
