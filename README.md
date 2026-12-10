# 스도쿠

Android와 iOS용 오프라인 Flutter 스도쿠.
초기 퍼즐 303개, 메모, 실행 취소, 기기 내 진행 저장.

## 시작

Flutter 3.50.2와 해당 Android SDK를 사용.
Windows에서 저장소 루트를 기준으로 실행하고 `flutter devices`에 나온 기기 ID를 지정.

```powershell
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d <android-device-id>
flutter build appbundle --release
```

| 경로 | 역할 |
| --- | --- |
| `lib/` | 공통 퍼즐·저장 형식·상태·화면 |
| `android/` | Android API 24 이상과 기존 DataStore 연동 |
| `ios/Runner/` | iOS 15 이상, iPhone·iPad, Swift 저장 연동 |
| `app/` | Kotlin 원본과 저장 호환 검증 기준 |
| `assets/puzzles.json` | 배포되는 303개 퍼즐과 고정 ID |

## 검증

```powershell
node tools/generate-puzzles.mjs --check
.\gradlew.bat testDebugUnitTest
flutter test -d <disposable-android-device-id> --dart-define=SUDOKU_DISPOSABLE_TEST=true integration_test/play_flow_test.dart
```

통합 시험은 저장 데이터를 초기화하므로 폐기 가능한 에뮬레이터에서 실행.
Windows에서 Android 패키지 도구 또는 Flutter AOT 컴파일러가 한글 경로를 읽지 못하면 영문 경로에 동일한 소스를 복사해 빌드 및 통합 시험 실행.
생성 명령 `node tools/generate-puzzles.mjs`는 Flutter 카탈로그만 갱신.
