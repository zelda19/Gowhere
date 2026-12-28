# Stage 05 Flutter App: Milestone Checklist

| Milestone | Scope | Status |
|---|---|---|
| **F0** | Scaffold `mobile/`, Android manifest, env template, Cafe Paper & Cornflower theme, constants, shell UI, ICM contracts | **done** |
| **F1** | No-login create/join board, recent boards, Eat/Trip board list | **done** |
| **F2** | Add/edit places, smart filters, distance, solo Pick for Me spinner | **done** |
| **F3** | Group outings, RSVP, live Broadcast votes, tie-breaker, lock winner | **done** |
| **F4** | Map & Diary views, photo upload, polish, release APK check | **done** |

## F0 Verification Log

- `flutter analyze`: exited `0` (`No issues found! (ran in 9.2s)`)
- `flutter test`: exited `0` (`00:00 +1: All tests passed!`)
- `flutter build apk --debug`: exited `0` (`✓ Built build/app/outputs/flutter-apk/app-debug.apk`, `346.5s`, installed NDK `28.2.13676358` & CMake `3.22.1`)
- Secret-scope check (`grep -rn -E "SUPABASE_SERVICE_ROLE_KEY|sb_secret_" mobile/`): `0 secret matches in mobile/`
- `git status --short app/`: `0 edits in app/`
- `python3 -I _tools/links.py --skip awesome-design-md`: `25 files, 40 links and inputs checked, 0 broken`

## F1 Verification Log

- `flutter analyze`: exited `0` (`No issues found! (ran in 2.0s)`)
- `flutter test`: exited `0` (`00:01 +10: All tests passed!`)
- `flutter build apk --debug`: exited `0` (`✓ Built build/app/outputs/flutter-apk/app-debug.apk`, `15.1s`)
- Audit fixes applied: `displayName` camelCase payload in `createWorkspace` & `joinWorkspace`, `_shareCodeRegex` tightened to `{8,32}`, `MemberPickerSheet` `"Back"` button when `canClose: false` pops back to `HomeScreen`, pull-to-refresh error `SnackBar`, empty `displayName` guard on member chip.
- Secret & peso check (`grep -rn -E "SUPABASE_SERVICE_ROLE_KEY|sb_secret_|₱" mobile/lib mobile/test`): `0 secret or peso matches`
- `git status --short app/`: `0 edits in app/`
- `python3 -I _tools/links.py --skip awesome-design-md`: `25 files, 40 links and inputs checked, 0 broken`

## F2 Verification Log

- `flutter analyze`: exited `0` (`No issues found! (ran in 2.2s)`)
- `flutter test`: exited `0` (`00:01 +21: All tests passed!`)
- `flutter build apk --debug`: exited `0` (`✓ Built build/app/outputs/flutter-apk/app-debug.apk`, `21.9s`)
- Secret & peso check (`grep -rn -E "SUPABASE_SERVICE_ROLE_KEY|sb_secret_|₱" mobile/lib mobile/test`): `0 secret or peso matches`
- `git status --short app/`: `0 edits in app/`
- `python3 -I _tools/links.py --skip awesome-design-md`: `25 files, 40 links and inputs checked, 0 broken`

## F3 Verification Log

- `flutter analyze`: exited `0` (`No issues found! (ran in 1.6s)`)
- `flutter test`: exited `0` (`00:01 +30: All tests passed!`)
- `flutter build apk --debug`: exited `0` (`✓ Built build/app/outputs/flutter-apk/app-debug.apk`, `23.4s`)
- Secret & peso check (`grep -rn -E "SUPABASE_SERVICE_ROLE_KEY|sb_secret_|₱" mobile/lib mobile/test`): `0 secret or peso matches`
- `git status --short app/`: `0 edits in app/`
- `python3 -I _tools/links.py --skip awesome-design-md`: `25 files, 40 links and inputs checked, 0 broken`

## F4 Verification Log

- `flutter analyze`: exited `0` (`No issues found! (ran in 2.0s)`)
- `flutter test`: exited `0` (`00:02 +33: All tests passed!`)
- `flutter build apk --debug`: exited `0` (`✓ Built build/app/outputs/flutter-apk/app-debug.apk`, `148.5s`)
- `flutter build apk --release --dart-define-from-file=.env.flutter.json`: exited `0` with OpenJDK 21 (`✓ Built build/app/outputs/flutter-apk/app-release.apk (57.6MB)`, `ls -lh`: `55M`, `195.9s`).
- Secret & peso check (`grep -rn -E "SUPABASE_SERVICE_ROLE_KEY|sb_secret_|₱" mobile/lib mobile/test`): `0 secret or peso matches`
- `git status --short app/`: `0 edits in app/`
- `python3 -I _tools/links.py --skip awesome-design-md`: `25 files, 40 links and inputs checked, 0 broken`

## UI Makeover Log (Tabled + Airbnb Editorial)

- Built `editorial_ui.dart` (`SlidingPillToggle<T>`, `DashedDivider`, `PressableScale` respecting `MediaQuery.disableAnimationsOf`) and `floating_nav_dock.dart` (Cafe Paper pill dock with `Board`, `Map`, `Diary`, and built-in Cornflower `+`).
- Decluttered Board header: slim `SlidingPillToggle<BoardMode>`, 2-row `FilterBar` (search pill + filter sheet + quick `Unvisited` & tri-state tag strip), compact `Group poll` + `Pick for Me` action bar, and floating `OutingFloatingPill` anchored above the dock when a poll is `open` or `locked`.
- Upgraded `PlaceCard` with `PressableScale`, `RepaintBoundary`, subtle bottom photo scrim, deterministic Tabled monogram stamp fallback, and overlapping friend-visit avatar dots (pre-computed in O(n) in `WorkspaceScreen`).
- Redesigned `DiaryTab` with `SlidingPillToggle<bool>`, `"Bill Out"` summary card with Fraunces metrics & `DashedDivider`, Polaroid Top 4 rail, and digital receipt timeline cards with monospace dates and color-coded dish verdict pills (`loved` / `liked` / `skip`).
- `flutter analyze`: exited `0` (`No issues found! (ran in 4.1s)`)
- `flutter test`: exited `0` (`00:03 +38: All tests passed!`)
- `flutter build apk --debug`: exited `0` (`✓ Built build/app/outputs/flutter-apk/app-debug.apk`, `38.4s`)
- `flutter build apk --release --dart-define-from-file=.env.flutter.json`: exited `0` with OpenJDK 21 (`✓ Built build/app/outputs/flutter-apk/app-release.apk (57.4MB)`, `ls -lh`: `55M`, `85.8s`)
- Secret & peso check (`grep -rn -E "SUPABASE_SERVICE_ROLE_KEY|sb_secret_|₱" mobile/lib mobile/test`): `0 secret or peso matches` (`grep_exit=1`)
- `git status --short app/`: `0 edits in app/`
- `python3 -I _tools/links.py --skip awesome-design-md`: `25 files, 40 links and inputs checked, 0 broken`

## v1.0.0 Signature Features Log

- Smart `"Fits group"` auto-filter in `place_filters.dart`, `filter_bar.dart`, and `workspace_screen.dart` (excludes spots visited by attending members and above `effectiveGroupBudgetCap`).
- Swipe-to-Vote deck (`swipe_vote_sheet.dart`) launched from `OutingPollSheet` (`Skip` / `Veto` / `Upvote` drag gestures + accessible buttons + remaining count).
- 1-tap shareable PNG card (`share_card_sheet.dart` via `RepaintBoundary.toImage` + `share_plus`): Winner variant wired in `SpinnerSheet` & `OutingPollSheet`, Bill Out variant wired in `DiaryTab`.
- Android `Share -> GoWhere` quick save (`AndroidManifest.xml`, `MainActivity.kt` `MethodChannel("app.gowhere/share_intent")`, `share_intent.dart`, `PlaceFormSheet` prefill, `HomeScreen` & `WorkspaceScreen`).
- Optional release keystore signing in `mobile/android/app/build.gradle.kts` with `mobile/android/key.properties` & `*.jks` added to root `.gitignore`.
- `flutter analyze`: exited `0` (`No issues found! (ran in 2.5s)`)
- `flutter test`: exited `0` (`00:04 +42: All tests passed!`)
- `flutter build apk --release --split-per-abi --dart-define-from-file=.env.flutter.json`: exited `0` with OpenJDK 21 (`app-arm64-v8a-release.apk`: `20.2MB`, `ls -lh`: `20M`, `176.8s`)
- `./gradlew --stop`: `1 Daemon stopped`
- Secret & peso check (`grep -rn -E "SUPABASE_SERVICE_ROLE_KEY|sb_secret_|₱" mobile/lib mobile/test`): `0 secret or peso matches` (`grep_exit=1`)
- `git status --short app/`: `0 edits in app/`
- `python3 -I _tools/links.py --skip awesome-design-md`: `25 files, 40 links and inputs checked, 0 broken`
