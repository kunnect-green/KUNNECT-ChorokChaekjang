import SwiftUI
import PhotosUI

/// 식물 사진 한 장을 찍는 곳
/// 카메라 화면 위에 지난 사진이 흐릿하게 겹쳐 보여서, 같은 자리·같은 구도로 찍기 쉬워요.
/// 카메라를 쓸 수 없으면 앨범에서 고를 수 있어요.
struct PhotoCapture: View {
    /// 고른 사진 (긴 변 1600px JPEG)
    @Binding var photo: Data?
    /// 겹쳐 보여 줄 지난 사진
    var ghost: Data?
    /// 시연용 그림의 순서 (카메라가 없는 시뮬레이터·시연 모드에서만 써요)
    var demoIndex: Int = 0
    /// 사진 틀의 가장 큰 높이. 셔터가 화면 밖으로 밀려나지 않게 해요.
    var maxHeight: CGFloat = 380

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var camera = CameraController()
    @State private var cameraReady = false
    @State private var cameraChecked = false
    @State private var showGhost = true
    @State private var pickerItem: PhotosPickerItem?
    @State private var isLoading = false
    @State private var loadFailed = false
    @State private var shutter = 0

    private var offersDemoPhoto: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return DemoMode.isOn
        #endif
    }

    var body: some View {
        VStack(spacing: 14) {
            frame
                .frame(maxWidth: .infinity)
            controls
            if loadFailed {
                Text("사진을 불러오지 못했어요. 다른 사진으로 한 번 더 해 볼까요?")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.accent)
            }
        }
        .task {
            cameraReady = await camera.start()
            cameraChecked = true
        }
        .onDisappear { camera.stop() }
        .task(id: pickerItem) { await loadPicked() }
        .sensoryFeedback(.impact(weight: .medium), trigger: shutter)
    }

    // MARK: 사진 틀
    private var frame: some View {
        GeometryReader { geo in
            ZStack {
                if let photo {
                    StoredPhoto(data: photo, id: photo.count, maxPoints: geo.size.height) { Palette.surfaceSunken }
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .transition(.opacity)
                } else if cameraReady {
                    CameraPreview(session: camera.session)
                    if showGhost, let ghost {
                        StoredPhoto(data: ghost, id: ghost.count, maxPoints: geo.size.height) { Color.clear }
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                            .opacity(0.32)
                            .allowsHitTesting(false)
                    }
                } else {
                    Palette.surfaceSunken
                    VStack(spacing: 10) {
                        if isLoading || !cameraChecked {
                            ProgressView()
                        } else {
                            Image(systemName: "camera")
                                .font(.title)
                                .foregroundStyle(Palette.textTertiary)
                            Text("카메라를 쓸 수 없어요.\n앨범에서 식물 사진을 골라 주세요.")
                                .font(Typo.caption)
                                .foregroundStyle(Palette.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
            }
        }
        .aspectRatio(PhotoPrint.aspect, contentMode: .fit)
        .padding(photo == nil ? 0 : 7)
        .background(Palette.print)
        .shadow(color: .black.opacity(photo == nil ? 0 : 0.16), radius: 6, y: 2)
        .frame(maxHeight: maxHeight)
        .animation(Motion.fluid(reduceMotion), value: photo == nil)
        .accessibilityElement()
        .accessibilityLabel(photo == nil ? "카메라 화면" : "찍은 식물 사진")
    }

    // MARK: 버튼
    @ViewBuilder
    private var controls: some View {
        if photo != nil {
            Button("다시 찍기") {
                photo = nil
                pickerItem = nil
            }
            .buttonStyle(QuietButtonStyle())
        } else {
            HStack {
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("앨범", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(QuietButtonStyle())
                .frame(maxWidth: .infinity, alignment: .leading)

                if cameraReady {
                    Button(action: takePhoto) {
                        Circle()
                            .fill(Palette.primary)
                            .frame(width: 62, height: 62)
                            .overlay(Circle().stroke(Palette.background, lineWidth: 3).padding(5))
                    }
                    .buttonStyle(PressableStyle(scale: 0.92))
                    .accessibilityLabel("사진 찍기")
                } else if offersDemoPhoto {
                    Button("시연용 사진 쓰기") {
                        photo = DemoPhoto.make(index: demoIndex)
                    }
                    .buttonStyle(QuietButtonStyle())
                    .fixedSize()
                }

                Group {
                    if cameraReady, ghost != nil {
                        Button {
                            showGhost.toggle()
                        } label: {
                            Label(showGhost ? "겹쳐보기 끄기" : "겹쳐보기", systemImage: "square.on.square.dashed")
                                .labelStyle(.iconOnly)
                                .font(.title3)
                        }
                        .buttonStyle(QuietButtonStyle(color: showGhost ? Palette.brand : Palette.textTertiary))
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private func takePhoto() {
        shutter += 1
        camera.capture { image in
            guard let image else { loadFailed = true; return }
            loadFailed = false
            photo = PhotoTool.compress(PhotoTool.centerCrop(image, aspect: PhotoPrint.aspect))
        }
    }

    private func loadPicked() async {
        guard let pickerItem else { return }
        isLoading = true
        loadFailed = false
        defer { isLoading = false }
        guard let data = try? await pickerItem.loadTransferable(type: Data.self) else {
            if !Task.isCancelled { loadFailed = true }
            return
        }
        // 원본을 풀지 않고 필요한 크기로 줄여서, 메인 스레드 밖에서 처리해요.
        let compressed = await Task.detached(priority: .userInitiated) { () -> Data? in
            guard let image = PhotoTool.downsample(data, maxPixels: PhotoTool.maxSide) else { return nil }
            return PhotoTool.compress(image)
        }.value
        guard !Task.isCancelled else { return }
        if let compressed { photo = compressed } else { loadFailed = true }
    }
}
