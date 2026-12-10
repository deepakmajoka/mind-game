# Reflex & Brain Age — Implementation Progress

Track every task, dependency, and file. Always read this file first before continuing, and never rewrite completed `[x]` items unless fixing a specific compiler or runtime error.

## 1. Project Initialization & Dependencies
- [x] Add `shared_preferences`, `google_mobile_ads`, `share_plus`, `path_provider`, `google_fonts` to `pubspec.yaml` and run `flutter pub get` (installed: shared_preferences 2.5.5, google_mobile_ads 7.0.0, share_plus 12.0.2, path_provider 2.1.5, google_fonts 8.1.0)

## 2. Android & iOS AdMob Configuration
- [x] Update `android/app/src/main/AndroidManifest.xml` with app label & AdMob Test App ID (`ca-app-pub-3940256099942544~3347511713`) and check `android/app/build.gradle.kts` `minSdk` (set `minSdk = 24`)
- [x] Update `ios/Runner/Info.plist` with app display name & AdMob Test App ID (`ca-app-pub-3940256099942544~1458002511`)

## 3. Core Layer
- [x] `lib/core/theme/app_theme.dart` — High-contrast dark neon Material 3 theme (`#0B0F19` bg, neon accents, `Space Grotesk` & `JetBrains Mono`)
- [x] `lib/core/services/storage_service.dart` — `SharedPreferences` wrapper (best scores, daily streak, last played date, games played counter, Brain Age, sound mute)
- [x] `lib/core/services/feedback_service.dart` — `HapticFeedback` + `SystemSound` wrapper respecting mute toggle
- [x] `lib/core/services/ad_service.dart` — AdMob Banner & Interstitial manager (test IDs, safe offline preload, interstitial every 3–4 completed games)
- [x] `lib/core/utils/brain_age_calculator.dart` — Normalized per-game scoring, percentiles, and combined Brain Age formula across all 5 games

## 4. Models
- [x] `lib/models/game_result.dart` — `GameType` enum, `GameResult` class (score, unit, isNewBest, percentile, timestamp, breakdown details)

## 5. Widgets
- [x] `lib/widgets/shareable_score_card.dart` — Styled `RepaintBoundary` scorecard widget for PNG capture & social sharing

## 6. Screens
- [x] `lib/screens/home_dashboard.dart` — Brain Age hero gauge card, Daily Streak badge, 5 game cards, Sound toggle
- [x] `lib/screens/result_screen.dart` — Score breakdown, New Best badge, Share button, Play Again, AdMob Banner
- [x] `lib/screens/games/reaction_game_screen.dart` — 5-trial millisecond Reaction Time test
- [x] `lib/screens/games/schulte_game_screen.dart` — 5x5 Schulte Table peripheral focus test
- [x] `lib/screens/games/number_memory_screen.dart` — Progressive Digit Span working memory test
- [x] `lib/screens/games/pattern_memory_screen.dart` — Progressive Visual Matrix pattern memory test
- [x] `lib/screens/games/stroop_test_screen.dart` — 30-second Stroop Color-Word interference sprint

## 7. App Wiring & Verification
- [x] `lib/main.dart` — App initialization, orientation/system UI setup, service wiring
- [x] Update `test/widget_test.dart` with unit & widget tests for `BrainAgeCalculator`, `StorageService`, and app smoke test
- [x] Run `flutter analyze` and `flutter test` (and verify Android/iOS build readiness) — `flutter analyze` passed (0 issues), all 4 test groups in `test/widget_test.dart` passed, and `flutter build apk --debug` built `build/app/outputs/flutter-apk/app-debug.apk` cleanly.


---

## 8. MindAge Rebrand & Dependencies (Phase 2)
- [x] Add `image_picker` to `pubspec.yaml` and run `flutter pub get` (installed: image_picker 1.2.2)
- [x] Update app display name to **MindAge** in `AndroidManifest.xml`, `Info.plist` (plus `NSPhotoLibraryUsageDescription`), `home_dashboard.dart`, `shareable_score_card.dart`, and `main.dart` / `result_screen.dart`

## 9. Core & Model Expansion (8-Game Support)
- [x] Update `lib/models/game_result.dart` (`GameType` enum + metadata for `sudoku`, `slidingPuzzle`, `numberConnect`)
- [x] Update `lib/core/theme/app_theme.dart` (`accentFor` & `iconFor` for the 3 new games)
- [x] Update `lib/core/utils/brain_age_calculator.dart` (score curves & 8-game MindAge calculation)
- [x] Create `lib/core/utils/sudoku_generator.dart` (pure-Dart 6×6 Quick & 9×9 Medium Sudoku generator & solver)

## 10. New Game Screens (Games 6–8)
- [x] `lib/screens/games/sudoku_game_screen.dart` — 6×6 & 9×9 Sudoku with notes, highlighting, 3-mistake limit, stopwatch
- [x] `lib/screens/games/sliding_puzzle_screen.dart` — 3×3 & 4×4 Picture Slide Puzzle with 4 procedural CustomPainter artworks + gallery photo picker, solvable shuffle, peek original, moves & timer
- [x] `lib/screens/games/number_connect_screen.dart` — Number Path Connect 1–15 with Hamiltonian curved node placement, continuous pan drawing, CCW self-intersection & wrong-node 3-lives penalty, stopwatch

## 11. Dashboard & Verification
- [x] Update `lib/screens/home_dashboard.dart` with cards for Sudoku, Picture Puzzle, and Number Path (1–15)
- [x] Update `test/widget_test.dart` with tests for Sudoku generator, 8-game BrainAgeCalculator, and the 3 new game screens
- [x] Run `flutter pub get`, `flutter analyze`, `flutter test`, and verify Android APK build — `flutter analyze` passed (0 issues), all 5/5 test suites passed, and `flutter build apk --debug` built `build/app/outputs/flutter-apk/app-debug.apk` cleanly.


---

## 12. Number Cutting 1–15 Upgrade (Phase 3)
- [x] Update `lib/models/game_result.dart` title/subtitle to **Number Cutting 1–15** (preserving `number_connect` storageKey)
- [x] Upgrade `lib/screens/games/number_connect_screen.dart` with random scattered non-overlapping placement, line thickness control (Thin 1.8px / Medium 3.2px / Thick 5.0px), stroke-width-aware CCW collision check, Solo Sequence Mode (1→15, 3 lives), and 2-Player Pass & Play Mode (any order, Cyan vs Magenta, 3 lives each, winner card + rematch)
- [x] Update `test/widget_test.dart` for Number Cutting 1–15 (Solo & 2-Player modes + thickness control) and run `flutter analyze` & `flutter test` — `flutter analyze` passed (0 issues) and 5/5 test suites passed.


---

## 13. MindAge 11-Game Expansion (Phase 4 — Games 9–11)
- [x] Update `lib/models/game_result.dart`, `lib/core/theme/app_theme.dart`, and `lib/core/utils/brain_age_calculator.dart` for `mentalMath`, `nBackMemory`, and `oddOneOut` (11-game MindAge support)
- [x] Create `lib/screens/games/mental_math_screen.dart` — Speed Mental Math Blitz (4 operation modes, 4 progressive difficulty tiers, 60s blitz, streak multiplier, smart distractors, -2s wrong penalty)
- [x] Create `lib/screens/games/nback_memory_screen.dart` — N-Back Shape Memory (1-Back & 2-Back toggle, 5 CustomPainter neon shapes, 25 trials, 2.0s cadence with 300ms blank gap, Match / No Match controls)
- [x] Create `lib/screens/games/odd_one_out_screen.dart` — Odd One Out Visual Perception (45s rush, 3×3 to 6×6 scaling grids, procedural asymmetric CustomPainter glyphs, Listener pointer-down, -1.5s penalty)
- [x] Update `lib/screens/home_dashboard.dart` with cards for Speed Math Blitz, N-Back Memory, and Odd One Out
- [x] Update `test/widget_test.dart` for all 11 games and run `flutter analyze` & `flutter test` — `flutter analyze` passed (0 issues) and 5/5 test suites passed.


---

## 14. Home Grid Redesign & Railway CBAT Psycho Test (Phase 5 — 5 Batteries)
- [x] Update `lib/models/game_result.dart`, `lib/core/theme/app_theme.dart`, and `lib/core/utils/brain_age_calculator.dart` with the 5 Railway CBAT Psycho Batteries (`psychoMemory`, `psychoDirections`, `psychoBrick`, `psychoConcentration`, `psychoPerceptual`) and `isPsychoBattery` flag
- [x] Create `lib/screens/games/psycho_memory_screen.dart` — Battery 1: Station & Building Memory Test (25s Memorize / 25s Recall on railway map)
- [x] Create `lib/screens/games/psycho_directions_screen.dart` — Battery 2: Following Directions (45s alternating 5×5 Alphabet Table & Watch Clock Direction Dial)
- [x] Create `lib/screens/games/psycho_brick_screen.dart` — Battery 3: Depth Perception 3D Isometric Brick Test (45s exact 3D AABB face-touching stack)
- [x] Create `lib/screens/games/psycho_concentration_screen.dart` — Battery 4: Concentration Digit & Figure Yes/No Match (45s blitz)
- [x] Create `lib/screens/games/psycho_perceptual_screen.dart` — Battery 5: Perceptual Speed Hexagon & Signal Test (45s odd-hexagon scan)
- [x] Redesign `lib/screens/home_dashboard.dart` with top 2-column "Railway CBAT Psycho Test (5 Batteries)" grid and bottom 2-column "Cognitive & Reflex Arena" grid
- [x] Update `test/widget_test.dart` for all 16 modules & 2-column dashboard, and run `flutter analyze` & `flutter test` — `flutter analyze` passed (0 issues) and 5/5 test suites passed.


---

## 15. 16 Parchi Passing Card Game (Phase 6 — 3 Modes + QR/TCP Multiplayer)
- [x] Add `qr_flutter` and `mobile_scanner` to `pubspec.yaml` and run `flutter pub get` (installed: qr_flutter 4.1.0, mobile_scanner 7.5.0)
- [x] Add `INTERNET`, `ACCESS_NETWORK_STATE`, and `CAMERA` permissions to `AndroidManifest.xml`, and `NSCameraUsageDescription` + `NSLocalNetworkUsageDescription` to `Info.plist`
- [x] Create `lib/models/parchi_models.dart` — 16-card Ramayan & Royal decks, card shuffling, smart bot card selection, and TCP JSON protocol helpers
- [x] Create `lib/widgets/parchi_card_widget.dart` — Shared folded/unfolded "Parchi" paper card widget with custom vector emblems & swipe-up/tap gestures (reused across all 3 modes)
- [x] Create `lib/core/services/local_parchi_server.dart` — Offline TCP socket server (port `4545`) & client controller, private `HAND_UPDATE` per socket, AI seat filling, live `CHAT_MSG` reactions, `PASS_CARD`, `CLAIM_SHOW`, and winner reveal
- [x] Create `lib/screens/games/parchi_bot_game_screen.dart` — Mode 1: Solo vs 3 Smart AI Bots with 4-seat square table, bot reaction delay (0.8s–1.4s), false-show 3s cooldown, and `ResultScreen` navigation
- [x] Create `lib/screens/games/parchi_pass_play_screen.dart` — Mode 2: Pass & Play (4 friends on 1 device) with full-screen privacy curtain, tap-to-peek, clockwise pass, and instant show winner reveal
- [x] Create `lib/screens/games/parchi_hotspot_screen.dart` — Mode 3: Local Wi-Fi/Hotspot 4-phone multiplayer with `QrImageView` host room (`mindage://<IP>:4545`), `MobileScanner` QR join + manual IP fallback, live emoji/quick-chat reactions, and 3s floating chat bubbles
- [x] Create `lib/screens/games/parchi_hub_screen.dart` — Theme picker (Ramayan vs Royal) and Mode picker (Bots / Pass & Play / Hotspot)
- [x] Add `parchiGame` to `lib/models/game_result.dart`, `lib/core/theme/app_theme.dart`, `lib/core/utils/brain_age_calculator.dart`, and prominent card on `lib/screens/home_dashboard.dart`
- [x] Update `test/widget_test.dart` for `ParchiDeck`, `LocalParchiServer` TCP loopback sync & privacy, and all new Parchi screens, then run `flutter analyze` & `flutter test` — `flutter analyze` passed (0 issues), 6/6 test suites passed, and `flutter build apk --debug` built `build/app/outputs/flutter-apk/app-debug.apk` cleanly.


---

## 16. Raja-Mantri-Chor-Sipahi: 1000-800-500-0 (Phase 7)
- [x] Create `lib/models/rmcs_models.dart` — 4 roles (`RAJA 1000`, `MANTRI 800`, `SIPAHI 500`, `CHOR 0`), round resolution (`+800` steal on wrong guess), cumulative totals, ranking, and JSON helpers
- [x] Create `lib/widgets/rmcs_scoreboard_sheet.dart` — CustomPainter royal icons (Crown, Scroll, Shield, Mask), folded/flipped Parchi card visuals, compact top scoreboard strip, and expandable round-by-round ledger table
- [x] Create `lib/core/services/local_rmcs_server.dart` — Offline TCP Host Server (port `4546`) & Client with strict private role delivery, AI-bot fill, live emoji/quick-chat reactions, and synced scoreboard history
- [x] Create `lib/screens/games/rmcs_bot_screen.dart` — Mode 1: Solo vs 3 AI Bots (`1.5s` bot Mantri guess suspense, dramatic flip reveal, `ResultScreen` finish)
- [x] Create `lib/screens/games/rmcs_pass_play_screen.dart` — Mode 2: Pass & Play on 1 Phone (4 custom friend names, hold-to-peek privacy curtain, Raja/Mantri reveal, Chor catch)
- [x] Create `lib/screens/games/rmcs_hotspot_screen.dart` — Mode 3: 4-Phone Wi-Fi/Hotspot Multiplayer (`mindage-rmcs://<IP>:4546` QR Host + `MobileScanner` Join + live chat bubbles + synced scoreboard)
- [x] Create `lib/screens/games/rmcs_hub_screen.dart` — 4 Custom Player Names setup, Round selector (`5`, `10`, `15`, `Endless`), and 3-mode launcher
- [x] Integrate `rmcsGame` into `lib/models/game_result.dart`, `lib/core/theme/app_theme.dart`, `lib/core/utils/brain_age_calculator.dart`, and add dedicated **Raja Mantri Chor Sipahi (1000-800-500-0)** card on `lib/screens/home_dashboard.dart`
- [x] Add unit & widget tests in `test/widget_test.dart` for `RmcsEngine` (1000/800/500/0 & wrong-guess swap), `LocalRmcsHostServer` TCP privacy, and all RMCS screens, then run `flutter analyze` & `flutter test` — `flutter analyze` passed (0 issues) and 7/7 test suites passed.


---

## 17. Four New Memory & Reflex Games (Phase 8 — 22 Modules Total)
- [x] Extend `lib/models/game_result.dart`, `lib/core/theme/app_theme.dart`, and `lib/core/utils/brain_age_calculator.dart` with `simonPiano`, `pianoTilesRush`, `cardFlipMemory`, and `shellShuffle` — Done, added all 4 `GameType` entries, metadata, neon colors/icons, and percentile curves.
- [x] Create `lib/screens/games/simon_piano_screen.dart` — Simon Memory Piano (6 glowing neon piano keys C–A, 550ms/200ms watch cadence, zero-latency Listener input, progressive sequence) — Done.
- [x] Create `lib/screens/games/piano_tiles_rush_screen.dart` — Classic Piano Tiles Reflex Rush (4 lanes, 60fps Ticker + CustomPainter falling tiles, progressive speed every 10 tiles, zero-latency Listener) — Done.
- [x] Create `lib/screens/games/card_flip_memory_screen.dart` — Card Flip Pair Match (4×4 & 4×5 toggle, 10 CustomPainter neon icons, 1.5s preview, 3D Matrix4.rotationY flip, 500ms mismatch hold, stopwatch) — Done.
- [x] Create `lib/screens/games/shell_shuffle_screen.dart` — Shell Shuffle Visual Tracker (5 progressive rounds, 4–5 orbs, 2 hidden golden stars, curved arc pairwise swaps, 3 lives, Listener guess) — Done.
- [x] Add all 4 new games to the **Cognitive & Reflex Arena** grid in `lib/screens/home_dashboard.dart` — Done, wired `SimonPianoScreen`, `PianoTilesRushScreen`, `CardFlipMemoryScreen`, and `ShellShuffleScreen` into `_openGame` and the Cognitive & Reflex Arena grid.
- [x] Update `test/widget_test.dart` for all 22 modules and run `flutter analyze` & `flutter test` — Done: `flutter analyze` passed with 0 issues, all 7/7 tests passed in `flutter test`, and `flutter build apk --debug` built `build/app/outputs/flutter-apk/app-debug.apk`.


---

## 18. Bug Fixes & Polish (Real Piano Audio + Card Flip Visibility)
- [x] Add `audioplayers` to `pubspec.yaml` and create `lib/core/services/piano_sound_service.dart` (pure-Dart 16-bit PCM WAV synthesizer for `C4–C5` with pre-cached `BytesSource` buffers and mute check) — Done, added `audioplayers: ^6.7.1` and built `PianoSoundService`.
- [x] Wire `PianoSoundService` into `lib/screens/games/simon_piano_screen.dart` (`C4–A4` on preview flash and user key press) and `lib/screens/games/piano_tiles_rush_screen.dart` (ascending/melodic piano sequence on tile hits) — Done, both piano games now synthesize zero-latency harmonic piano notes.
- [x] Fix `lib/screens/games/card_flip_memory_screen.dart` — 2.5s initial preview with `"MEMORIZE POSITIONS!"` countdown, reliable high-contrast front card rendering (`#1A243B` + bold symbols, no inverted/clipped matrix), 800ms mismatch hold, and 1-use `"Peek (1)"` button (1.2s reveal) — Done.
- [x] Update `test/widget_test.dart` if needed, run `flutter pub get`, `flutter analyze`, `flutter test`, and update `PROGRESS.md` — Done: `flutter pub get`, `flutter analyze` (0 issues), and `flutter test` (8/8 suites passed) all succeeded.
