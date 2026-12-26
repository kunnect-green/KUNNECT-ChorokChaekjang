import SwiftUI

// MARK: - 글꼴
/// 시스템 글꼴(한글은 Apple SD Gothic Neo)을 텍스트 스타일로 써서, 아이폰의 '글자 크기' 설정을 따라 커지고 작아져요.
/// 화면마다 큰 질문 한 줄(display)이 주인공이고, 나머지는 그 아래에 조용히 놓여요.
enum Typo {
    static let display = Font.system(.title2, weight: .bold)          // 기본 22pt — 화면의 질문
    static let title = Font.system(.title3, weight: .semibold)        // 기본 20pt
    static let headline = Font.headline                                // 17pt semibold
    static let body = Font.callout                                     // 16pt
    static let letter = Font.body                                      // 17pt — 편지 본문
    static let caption = Font.footnote                                 // 13pt
    static let label = Font.caption.weight(.semibold)                  // 12pt — 작은 머리말
    static let number = Font.system(.title3, weight: .semibold).monospacedDigit()
}

/// 크기별 자간(pt). 큰 글자일수록 글자 사이가 벌어져 보여서 조금 좁혀요.
enum Tracking {
    static let display: CGFloat = -0.5
    static let title: CGFloat = -0.3
}

// MARK: - 날짜 표기
enum DateText {
    private static let locale = Locale(identifier: "ko_KR")

    /// 11월 3일 (화)
    static func short(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).month().day().weekday(.abbreviated))
    }

    /// 11월 3일
    static func monthDay(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).month().day())
    }

    /// 2026년 11월 3일
    static func full(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).year().month().day())
    }

    static let weekdays = ["일", "월", "화", "수", "목", "금", "토"]   // Calendar 1…7

    static func weekday(_ value: Int) -> String {
        weekdays[min(max(value, 1), 7) - 1] + "요일"
    }
}
