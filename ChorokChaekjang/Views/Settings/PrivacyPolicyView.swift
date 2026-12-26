import SwiftUI

/// 개인정보 처리방침 (앱 안 요약)
struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                group("기기에만 두는 것", "식물 사진, 식물 상태와 해 준 돌봄, 고른 감정 카드, 한 줄, 편지 원문은 모두 이 아이폰 안에만 저장돼요. 회원가입이 없고, 광고·분석 도구도 쓰지 않아요.")
                group("누구와도 나누지 않아요", "기록은 개발자도, 어떤 기관도 볼 수 없어요. 앱에는 기록을 기기 밖으로 보내는 기능이 없어요.")
                group("내보내기", "'내 기록 내보내기'를 누를 때만, 이용자가 고른 곳(파일, 메시지, 메일 등)으로 기록과 사진이 전달돼요.")
                group("위기 표현", "한 줄이나 편지에 위기 표현이 보이면 내용을 분석하거나 판단하지 않고, 상담 창구(자살예방 상담전화 109, 정신건강 위기상담전화 1577-0199)만 안내해요.")
                group("권한", "카메라와 사진은 식물 사진을 남길 때만 써요. 알림은 켰을 때만, 주 1회까지의 안부와 편지 도착에만 써요. Face ID는 잠금을 켰을 때만 써요.")
                group("지우기", "설정 > 모든 기록 지우기, 또는 앱을 삭제하면 모든 기록이 사라져요.")
                group("문의", AppInfo.supportEmail)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .background(PaperBackground())
        .navigationTitle("개인정보 처리방침")
        .toolbar(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func group(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Typo.headline).foregroundStyle(Palette.text)
            Text(body).font(Typo.body).foregroundStyle(Palette.textSecondary).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 16)
        .overlay(alignment: .bottom) { Rule() }
    }
}
