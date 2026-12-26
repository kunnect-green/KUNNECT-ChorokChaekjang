# 초록책장

2026년 2학기 테크포임팩트 캠퍼스 · 고려대학교 KU:NNECT × 그린테라피

원예테라피 참여자가 집에서도 식물을 살피며 자신의 마음을 돌아볼 수 있도록 만든 iOS 프로토타입입니다.

## 이용 흐름

1. 자신의 식물을 등록하고 ‘들여다보기’에서 식물의 상태와 돌봄 행동을 고릅니다.
2. 현재 감정을 선택하고 원하면 짧은 기록을 남깁니다.
3. 식물의 답장과 짧은 돌봄 활동을 확인합니다.
4. 책장에서 지난 기록을 돌아봅니다.

## 실행 방법

macOS와 Xcode 26을 기준으로 작성했습니다. 앱의 최소 지원 버전은 iOS 17입니다.

1. 저장소 전체를 내려받아 Xcode에서 `ChorokChaekjang.xcodeproj`를 엽니다.
2. `ChorokChaekjang` 스킴과 지원하는 iPhone 시뮬레이터를 선택하고 Run을 실행합니다.
3. 실제 기기에 설치하려면 앱과 위젯 타깃의 Signing & Capabilities에서 개발 팀과 고유한 Bundle ID를 설정합니다. 두 타깃에 동일한 App Group을 등록하고 `Shared/SharedStore.swift`의 appGroupID와 일치시킵니다.

## 프로젝트 구성

| 경로 | 내용 |
| --- | --- |
| ChorokChaekjang/ | SwiftUI 화면, SwiftData 모델, 앱 기능과 리소스 |
| ChorokWidget/ | WidgetKit 위젯 |
| Shared/ | 앱과 위젯의 공통 코드 |
| Config/ | 권한 및 위젯 설정 |
| ChorokChaekjang.xcodeproj/ | Xcode 프로젝트와 공유 스킴 |
| project.yml | XcodeGen을 위한 예비 설정 |

공개용 사본은 개발 팀 서명 설정을 비우고 앱과 위젯의 식별자를 프로젝트용 예시 값으로 통일했습니다. 기관 연락처 중 휴대전화 번호는 제외하고 해당 번호로 연결하는 링크는 비활성화했습니다. 이 저장소는 iOS 소스코드만 포함합니다.
