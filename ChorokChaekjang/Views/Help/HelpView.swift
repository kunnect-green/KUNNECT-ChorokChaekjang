import SwiftUI
import MapKit

/// 도움받을 곳 — 초록책장은 진단·치료를 하지 않아요. 이야기할 수 있는 곳만 알려요.
struct HelpView: View {
    /// 한 줄에서 위험 신호가 보였을 때 true — 24시간 상담전화와 112·119 안내를 맨 위에 보여 줘요.
    var urgent: Bool = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// 이름 칸 폭 — 글자 크기를 따라 같이 넓어져요.
    @ScaledMetric(relativeTo: .footnote) private var labelWidth: CGFloat = 64
    private typealias Place = HelpResource.GreenTherapy
    private typealias Crisis = HelpResource.Crisis

    private func row(_ symbol: String, _ title: String, _ value: String) -> some View {
        // 아주 큰 글자에서는 이름과 내용을 위아래로 놓아요.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return layout {
            Label(title, systemImage: symbol)
                .font(Typo.caption)
                .foregroundStyle(Palette.textSecondary)
                .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : labelWidth, alignment: .leading)
            Text(value)
                .font(Typo.body)
                .foregroundStyle(Palette.brand)
                .multilineTextAlignment(.leading)
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        NavigationStack {
            List {
                // 개인 사용자 버전(specs/007): 24시간 상담전화는 늘 맨 위에 두고, 기관(그린테라피) 연락처는 v2로 미뤘어요.
                    Section(urgent ? Crisis.title : "이야기할 수 있는 곳 · 24시간") {
                        ForEach(Crisis.lines) { line in
                            if let url = line.url {
                                Link(destination: url) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(line.name).font(Typo.headline).foregroundStyle(Palette.text)
                                            Text(line.detail).font(Typo.caption).foregroundStyle(Palette.textSecondary)
                                        }
                                        Spacer()
                                        Label(line.number, systemImage: "phone.fill")
                                            .font(Typo.headline)
                                            .foregroundStyle(Palette.brand)
                                    }
                                }
                                .accessibilityLabel("\(line.name) \(line.number)에 전화하기, 24시간")
                            }
                        }
                        Text(Crisis.emergencyNote)
                            .font(Typo.caption).foregroundStyle(Palette.textSecondary)
                    }
                Section {
                    Text(HelpResource.note)
                        .font(Typo.body)
                        .foregroundStyle(Palette.text)
                        .lineSpacing(3)
                }
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .navigationTitle("도움받을 곳")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

/// 도움받을 곳의 위치를 작게 보여 주는 지도
/// 좌표를 짐작해서 넣지 않고, 주소로 찾아서 핀을 꽂아요. 누르면 지도 앱에서 열려요.
private struct HelpLocationMap: View {
    private typealias Place = HelpResource.GreenTherapy

    @Environment(\.openURL) private var openURL
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var position: MapCameraPosition = .automatic
    @State private var failed = false

    var body: some View {
        ZStack {
            if let coordinate {
                Map(position: $position, interactionModes: []) {
                    Marker(Place.name, systemImage: "leaf.fill", coordinate: coordinate)
                        .tint(Palette.brand)
                }
            } else {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Palette.surfaceSunken)
                if failed {
                    Label("지도 앱에서 위치 보기", systemImage: "map")
                        .font(Typo.caption).foregroundStyle(Palette.brand)
                } else {
                    ProgressView()
                }
            }
        }
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture {
            if let url = Place.mapsURL { openURL(url) }
        }
        .accessibilityElement()
        .accessibilityLabel("\(Place.name) 위치 지도, \(Place.address)")
        .accessibilityHint("지도 앱에서 열기")
        .accessibilityAddTraits(.isButton)
        .task { await locate() }
    }

    private func locate() async {
        guard coordinate == nil else { return }
        // 정확한 좌표가 있으면 그걸 써요.
        if let fixed = Place.coordinate {
            let found = CLLocationCoordinate2D(latitude: fixed.latitude, longitude: fixed.longitude)
            coordinate = found
            position = .region(MKCoordinateRegion(center: found, latitudinalMeters: 600, longitudinalMeters: 600))
            return
        }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = Place.searchAddress
        request.resultTypes = [.address, .pointOfInterest]
        guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else {
            failed = true
            return
        }
        let found: CLLocationCoordinate2D
        if #available(iOS 26.0, *) {
            found = item.location.coordinate
        } else {
            found = item.placemark.coordinate
        }
        coordinate = found
        position = .region(MKCoordinateRegion(center: found, latitudinalMeters: 800, longitudinalMeters: 800))
    }
}
