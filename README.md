# Cellbirch Sudoku

Flutter로 만든 Android와 iOS용 스도쿠 게임 앱

## 화면

| Entry | Home | Play |
| :---: | :---: | :---: |
| <img src="https://github.com/user-attachments/assets/427396bb-4b75-4e39-b258-e14b3beeed5c" alt="Entry" width="195"> | <img src="https://github.com/user-attachments/assets/d25384a1-a4fb-4a80-b9fe-5bf439c0d983" alt="Home" width="195"> | <img src="https://github.com/user-attachments/assets/51d895d5-338b-4d82-819a-0864101036a4" alt="Play" width="195"> |

| Complete | Stats | Settings |
| :---: | :---: | :---: |
| <img src="https://github.com/user-attachments/assets/e0a3a394-183c-4b0e-8412-c2ff5dd56f1b" alt="Complete" width="195"> | <img src="https://github.com/user-attachments/assets/f9504fc1-376c-42f8-8049-87f82d2137ab" alt="Stats" width="195"> | <img src="https://github.com/user-attachments/assets/ea1dfa02-d54a-453f-ac94-78125ca41398" alt="Settings" width="195"> |

## 아키텍처

Git으로 관리하는 소스·설정·리소스·문서 폴더와 주요 파일

```text
.
├── android/                          # Flutter 앱의 Android 프로젝트 및 Gradle 설정
│   ├── app/                          # Android 앱 모듈
│   │   └── src/                      # 빌드 유형별 소스와 테스트
│   │       ├── debug/                # 디버그용 AndroidManifest.xml
│   │       ├── main/                 # 앱 매니페스트, Kotlin 코드, 리소스
│   │       │   ├── kotlin/dev/sudoku/offline/  # Flutter 호스트와 DataStore 저장 연동
│   │       │   │   ├── MainActivity.kt       # Flutter 저장 채널 등록
│   │       │   │   └── AndroidGameStore.kt   # DataStore 게임 진행 저장·복구
│   │       │   └── res/               # Android 리소스
│   │       │       ├── drawable-v21/  # API 21 이상용 시작 화면 배경
│   │       │       ├── drawable-v26/  # API 26 이상용 적응형 앱 아이콘
│   │       │       ├── drawable/      # 앱 아이콘과 기본 시작 화면 배경
│   │       │       ├── values-night/  # 야간 테마와 색상
│   │       │       ├── values/        # 기본 테마, 색상, 아이콘 색상
│   │       │       └── xml/           # 지원 언어와 데이터 추출 규칙
│   │       ├── profile/              # 프로파일 빌드용 AndroidManifest.xml
│   │       └── test/                 # Android JVM 단위 테스트
│   │           └── kotlin/dev/sudoku/offline/  # AndroidGameStoreTest.kt의 저장 호환성·복구 테스트
│   └── gradle/                       # Flutter Android Gradle 설정
│       └── wrapper/                  # Gradle 배포 버전 설정
├── app/                              # 기존 Kotlin Android 앱과 저장 호환성 검증 기준
│   └── src/                          # Kotlin 원본 소스와 테스트
│       ├── androidTest/              # 기기·에뮬레이터 계측 테스트
│       │   └── java/dev/sudoku/offline/  # 화면, 대화상자, 플레이, 저장, 아이콘 테스트
│       ├── main/                     # 원본 앱 매니페스트, 소스, 리소스
│       │   ├── assets/               # Flutter 앱에도 포함되는 서드파티 라이선스
│       │   ├── java/dev/sudoku/offline/  # Kotlin 화면, 상태, 퍼즐, 로컬 저장 구현
│       │   └── res/                  # 원본 앱 Android 리소스
│       │       ├── drawable-v26/     # 적응형 앱 아이콘
│       │       ├── drawable/         # 앱 아이콘과 게임 조작 아이콘
│       │       ├── values-night/     # 야간 테마
│       │       ├── values/           # 문자열, 퍼즐 옵션, 저장 설정, 테마
│       │       └── xml/              # 지원 언어와 데이터 추출 규칙
│       └── test/                     # Kotlin 원본 JVM 단위 테스트
│           └── java/dev/sudoku/offline/  # 게임 규칙, ViewModel, 스냅샷 테스트
├── assets/                           # Flutter 배포용 퍼즐, 아이콘, 라이선스
│   ├── fonts/                        # 앱 글꼴과 OFL 라이선스
│   └── puzzles.json                  # 배포 퍼즐과 고정 ID
├── docs/                             # 출시 자료
│   └── release/                     # 정책 문서와 스토어 자료
│       └── store-assets/             # 스토어 아이콘, 홍보 이미지, 화면 캡처
│           └── foldables/            # 폴더블 외부·내부 화면 캡처
├── gradle/                           # 루트 Kotlin Android 프로젝트의 Gradle 설정
│   └── wrapper/                      # 루트 Gradle 래퍼 JAR과 배포 버전 설정
├── integration_test/                 # 기기에서 플레이·저장·복원을 확인하는 통합 테스트
│   └── play_flow_test.dart           # 플레이 흐름과 기존 저장 데이터 이전 검증
├── ios/                              # Flutter 앱의 iOS 프로젝트
│   ├── Flutter/                      # Flutter 빌드 설정과 프레임워크 정보
│   ├── Runner.xcodeproj/             # Xcode 앱 프로젝트와 빌드 대상 설정
│   │   ├── project.xcworkspace/      # Xcode 프로젝트 내부 워크스페이스
│   │   │   └── xcshareddata/         # 내부 워크스페이스 공유 설정
│   │   └── xcshareddata/             # 프로젝트 공유 빌드 설정
│   │       └── xcschemes/            # Runner 빌드·실행 스킴
│   ├── Runner.xcworkspace/           # Xcode 작업 공간
│   │   └── xcshareddata/             # 워크스페이스 공유 설정
│   ├── Runner/                      # Swift 호스트, 네이티브 저장소, 앱 설정
│   │   ├── Assets.xcassets/          # 앱 아이콘과 시작 이미지 카탈로그
│   │   │   ├── AppIcon.appiconset/   # 크기별 앱 아이콘
│   │   │   └── LaunchImage.imageset/ # 해상도별 시작 이미지
│   │   ├── Base.lproj/              # 메인·시작 화면 스토리보드
│   │   └── IOSGameStore.swift        # iOS 게임 진행·프로필 파일 저장과 복구
│   └── RunnerTests/                  # iOS 네이티브 저장 테스트
├── lib/                              # Flutter 공통 앱 코드
│   ├── game/                        # 스도쿠 규칙·퍼즐·게임 상태
│   │   ├── game_controller.dart     # 게임 입력, 타이머, 세션 저장 제어
│   │   ├── game_snapshot.dart       # 게임 진행 스냅샷과 직렬화
│   │   ├── puzzle_catalog.dart      # 퍼즐 카탈로그, 난이도, 일일 퍼즐 선택
│   │   └── sudoku_game.dart          # 보드 규칙, 메모, 실행 취소
│   ├── storage/                     # 저장소 연동과 프로필 관리
│   │   ├── game_profile.dart        # 프로필 설정, 기록, 저장 형식 이전
│   │   └── game_store.dart          # 저장소 인터페이스와 네이티브 채널
│   ├── ui/                          # Flutter 화면과 레이아웃
│   │   ├── stitch_home.dart         # 시작·홈 화면
│   │   ├── stitch_secondary.dart    # 완료·통계·설정 화면
│   │   ├── storage_screen.dart      # 저장 오류와 복구 화면
│   │   ├── sudoku_dialogs.dart      # 플레이 중 대화상자
│   │   ├── sudoku_screen.dart       # 플레이 화면, 보드, 숫자 키패드
│   │   └── sudoku_viewport.dart     # 화면 크기와 폴더블에 따른 레이아웃
│   └── main.dart                    # 앱 진입점, 초기화, 화면 전환과 세션 연결
├── test/                             # Flutter 단위·위젯 테스트
│   ├── game/                        # 게임 규칙, 퍼즐, 컨트롤러, 스냅샷 테스트
│   ├── storage/                     # 저장 채널과 프로필 이전 테스트
│   ├── ui/                          # 시작·플레이 화면, 저장 슬롯, 레이아웃 테스트
│   └── app_test.dart                # 앱 초기화, 탐색, 설정 등 위젯 테스트
└── tools/                            # 퍼즐 생성과 출시 검증 도구
    ├── generate-puzzles.mjs          # Flutter 퍼즐 생성 및 Flutter·Kotlin 카탈로그 검증
    ├── run-android-integration-qa.mjs  # 폐기용 Android 에뮬레이터 통합 테스트
    └── VerifyUploadBundle.java      # Android App Bundle 업로드 서명·앱 ID 검증
```

## Android 통합 테스트

별도로 만든 `CellbirchQa24` 또는 `CellbirchQa36` 에뮬레이터를 시작한 뒤 실행한다.
아래 일련번호는 `adb devices`로 확인한 QA 기기 번호로 바꾼다.

```powershell
flutter pub get
node tools/run-android-integration-qa.mjs emulator-5556
```

실행 도구가 에뮬레이터 이름과 API 수준을 확인하며, 일반 앱이나 미리보기 앱이 설치된 기기에서는 실행을 중단한다.
통합 테스트는 저장 데이터를 초기화하고 테스트 앱을 제거하므로 이 실행 도구를 사용한다.
