import SwiftUI

// MARK: - 움직임 규칙
/// Apple의 'Designing Fluid Interfaces'(WWDC 2018) 원칙을 초록책장에 맞춘 값이에요.
/// - 기본은 튕기지 않는 스프링(damping 1.0). 손으로 밀거나 튕긴 뒤에만 살짝 넘쳤다 돌아와요(0.8).
/// - 스프링은 지금 화면에 보이는 위치와 속도에서 이어서 움직여서, 중간에 다시 잡아도 끊기지 않아요.
/// - '동작 줄이기'를 켠 사람에게는 미끄러짐·튕김 대신 짧은 크로스페이드를 써요.
enum Motion {
    /// 화면 요소의 기본 움직임 — 넘치지 않고 차분하게 멈춰요 (damping 1.0, response 0.4)
    static let standard = Animation.spring(response: 0.4, dampingFraction: 1.0)
    /// 누름 피드백 — 손이 닿는 순간 바로 (response 0.2)
    static let press = Animation.spring(response: 0.2, dampingFraction: 1.0)
    /// 손가락을 1:1로 따라갈 때 — 아주 짧은 스프링이라 다시 잡아도 튀지 않아요
    static let track = Animation.interactiveSpring(response: 0.15, dampingFraction: 1.0, blendDuration: 0.1)
    /// 버튼이 눌려 내려갈 때 — 손이 닿는 순간 바로
    static let pressIn = Animation.easeOut(duration: 0.06)
    /// 버튼을 놓았을 때 — 살짝 넘쳤다 돌아오는 스프링 (듀오링고 버튼처럼 통 튀어 올라와요)
    static let pressOut = Animation.spring(response: 0.34, dampingFraction: 0.5)
    /// 아주 짧게 쳐도 눌린 모습을 이만큼은 보여 줘요(초)
    static let minimumPress: Double = 0.11
    /// 동작 줄이기가 켜졌을 때
    static let reduced = Animation.easeInOut(duration: 0.2)

    /// 동작 줄이기 설정에 맞춘 기본 움직임
    static func fluid(_ reduceMotion: Bool) -> Animation { reduceMotion ? reduced : standard }

    /// 손을 놓은 뒤의 회전·되돌아오기 (Apple 회전 값: damping 0.8, response 0.4)
    /// 손가락의 속도를 initialVelocity로 넘겨 받아, 끌던 움직임과 이어지는 스프링이 돼요.
    /// - Parameter relativeVelocity: 남은 거리 대비 속도 = 손가락 속도 ÷ (목표값 − 현재값)
    static func momentum(relativeVelocity: Double = 0) -> Animation {
        let response = 0.4, damping = 0.8, mass = 1.0
        let stiffness = pow(2 * .pi / response, 2) * mass
        let friction = 4 * .pi * damping * mass / response
        return .interpolatingSpring(mass: mass, stiffness: stiffness, damping: friction,
                                    initialVelocity: relativeVelocity)
    }
}

// MARK: - 단계 이동 전환
extension AnyTransition {
    /// 앞으로 가면 오른쪽에서 들어와 왼쪽으로 나가고, 뒤로 가면 정확히 그 길을 되짚어요.
    /// (들어온 길로 나가야 공간이 일관돼 보여요)
    static func step(forward: Bool, reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)
        )
    }
}

// MARK: - 눌림 피드백
/// 손이 닿는 순간(손을 떼기 전에) 살짝 작아져요. 타일·칩·카드처럼 큰 탭 대상에 써요.
struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        PressTracker(isPressed: configuration.isPressed) { pressed in
            configuration.label
                .scaleEffect(pressed && !reduceMotion ? scale : 1)
                .opacity(pressed && reduceMotion ? 0.7 : 1)
        }
    }
}

// MARK: - 고무줄 경계
/// 경계를 넘어 당길수록 덜 따라와요. 딱 멈추는 대신 '더는 없어'를 부드럽게 알려 줘요.
/// 아무리 당겨도 dimension보다 멀리 가지 않아요.
func rubberband(_ offset: CGFloat, dimension: CGFloat, constant: CGFloat = 0.55) -> CGFloat {
    (offset * dimension * constant) / (dimension + constant * abs(offset))
}

/// rubberband의 기울기 — 손가락 속도를 화면 속도로 바꿀 때 써요.
func rubberbandSlope(_ offset: CGFloat, dimension: CGFloat, constant: CGFloat = 0.55) -> CGFloat {
    let denominator = dimension + constant * abs(offset)
    return (dimension * dimension * constant) / (denominator * denominator)
}

// MARK: - 책으로 들어가는 확대 전환
/// 누른 버튼에서 책 화면이 커지며 열리고, 돌아올 때는 그 버튼으로 다시 작아져요. (iOS 18+, 그 아래는 기본 밀기)
enum BookZoom {
    static let banner = "book.banner"
    static let path = "book.path"
}

extension View {
    @ViewBuilder
    func bookZoomSource(_ id: String, in namespace: Namespace.ID?) -> some View {
        if #available(iOS 18.0, *), let namespace {
            matchedTransitionSource(id: id, in: namespace) { $0.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)) }
        } else {
            self
        }
    }

    @ViewBuilder
    func bookZoomDestination(_ id: String, in namespace: Namespace.ID?) -> some View {
        if #available(iOS 18.0, *), let namespace {
            navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}
