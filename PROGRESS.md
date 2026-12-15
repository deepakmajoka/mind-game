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


---

## 19. Universal Interstitial Ad Overhaul & 5 New Mini-Games (Phase 9 — 27 Modules Total)
- [x] Update `lib/core/services/ad_service.dart` (`showInterstitialAd(onComplete: ...)` at 100% frequency, immediate preload/reload, offline/no-fill safe fallback) & `lib/widgets/game_exit_guard.dart` (`PopScope(canPop: false)` universal exit handler) — Done.
- [x] Wire `GameExitGuard` & 100% completion interstitials across ALL existing game screens (Arena, CBAT Psycho, 16 Parchi, and RMCS) — Done, wrapped all 26 playable game screens with `GameExitGuard` and wired 100% completion interstitials across all ResultScreen and multiplayer end states.
- [x] Create `lib/screens/games/neon_snake_screen.dart` — Neon Mind Snake (20×20 grid, swipe + D-pad, target vs distractor color rule switching every 5 orbs, speed scaling, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Create `lib/screens/games/tower_hanoi_screen.dart` — Tower of Hanoi (3/4/5 neon rings, 3 pegs, strict size validation with red flash, optimal `2^N - 1` counter, timer, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Create `lib/screens/games/water_sort_screen.dart` — Color Water Sort (procedural solvable 5–7 tube puzzles with 2 buffer tubes, pour animation, Undo & Restart, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Create `lib/screens/games/word_anagram_screen.dart` — Word Anagram Blitz (150+ built-in 4/5/6-letter English words, 60s sprint, letter tiles + slots, Shuffle/Clear, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Create `lib/screens/games/maze_runner_screen.dart` — Neon Maze Runner (recursive backtracker DFS 13×17 to 17×23 mazes, finger-drag + swipe-to-slide, Fog of War memory toggle, stopwatch, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Integrate `neonSnake`, `towerHanoi`, `waterSort`, `wordAnagram`, and `mazeRunner` into `lib/models/game_result.dart`, `lib/core/theme/app_theme.dart`, `lib/core/utils/brain_age_calculator.dart`, and `lib/screens/home_dashboard.dart` — Done, 27-module suite wired cleanly into 2-column grid.
- [x] Update `test/widget_test.dart` for `AdService` 100% frequency, `GameExitGuard` back-interstitial flow, and all 27 modules; run `flutter analyze`, `flutter test`, and verify build — Done: `flutter analyze` passed (0 issues), 10/10 tests passed in `flutter test`, and `flutter build apk --debug` built `build/app/outputs/flutter-apk/app-debug.apk`.


---

## 20. UI Polish + 5 New Cognitive Mini-Games (Phase 10 — 32 Modules Total)
- [x] Polish `lib/screens/games/neon_snake_screen.dart` — 72×72 Electric Neon Green (`#00E676`) ergonomic D-Pad buttons with `Listener(onPointerDown: ...)` & haptic `FeedbackService.tap()` — Done.
- [x] Polish `lib/screens/games/tower_hanoi_screen.dart` — top rule hint pill, `?` rules bottom-sheet modal with ring diagrams, `START` / `HELPER` / `GOAL` peg labels, pulsing lifted ring, and green valid-target highlights — Done.
- [x] Extend `lib/models/game_result.dart`, `lib/core/theme/app_theme.dart`, and `lib/core/utils/brain_age_calculator.dart` with `vanishingTicTacToe`, `minesweeper`, `nonogram`, `game2048`, and `reverseDirection` — Done.
- [x] Create `lib/screens/games/vanishing_tictactoe_screen.dart` — Vanishing Tic-Tac-Toe (Vs Smart AI & 2P Pass & Play, 3-piece cap with pulsing about-to-vanish indicator, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Create `lib/screens/games/minesweeper_screen.dart` — Minesweeper Logic Grid (6×6 & 8×8, guaranteed safe 1st tap, 0-region flood-fill, neon numbers 1–6, Dig/Flag toggle & long-press flag, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Create `lib/screens/games/nonogram_screen.dart` — Nonogram Picture Cross (5×5 procedural solvable boards, row/col run-length clues, Fill & Cross-Out modes, 3 lives, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Create `lib/screens/games/game_2048_screen.dart` — 2048 Number Merge (4×4 grid, horizontal/vertical swipe merges, 1-step Undo, total merge score, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Create `lib/screens/games/reverse_direction_screen.dart` — Reverse Direction Reflex (45s Stroop-style arrow blitz, Green=SAME / Red=OPPOSITE frames, 4 large zero-latency `Listener` buttons, `GameExitGuard` + `ResultScreen`) — Done.
- [x] Wire all 5 new games into `lib/screens/home_dashboard.dart`, update `test/widget_test.dart` for 32 modules, and run `flutter analyze`, `flutter test`, and debug APK build — Done: `flutter analyze` passed (0 issues), 10/10 tests passed in `flutter test`, and `flutter build apk --debug` built `build/app/outputs/flutter-apk/app-debug.apk`.


---

## 21. Perceptual Glyph & Odd-One-Out Generator Fix
- [x] Update `lib/screens/games/odd_one_out_screen.dart` — ban rotation-only on symmetrical glyphs (`dotCluster`), enforce structural mutations (missing 1 dot, extra 5th center dot, contrasting Amber/Magenta dot, missing hexagon edge, L-dot cluster, triangle with tick mark) — Done.
- [x] Update `lib/screens/games/psycho_perceptual_screen.dart` — enforce unambiguous structural mutations (missing edge / spoke / dot / no inner triangle / distinct center color) independent of rotation — Done.
- [x] Add randomized generator invariant tests in `test/widget_test.dart` (200 rounds) and run `flutter analyze` & `flutter test` — Done: `flutter analyze` passed (0 issues) and 11/11 test suites passed.


---

## 22. Mid-Game Interstitial Ad Audit & Tower of Hanoi Progressive Levels
- [x] Add `_isShowingInterstitial` re-entrancy lock to `lib/core/services/ad_service.dart` and `_adShownForRun` + `if (didPop) return;` strict guard support to `lib/widgets/game_exit_guard.dart` — Done.
- [x] Audit & guard all 6 direct-trigger game screens (`number_connect_screen.dart`, `minesweeper_screen.dart`, `nonogram_screen.dart`, `vanishing_tictactoe_screen.dart`, `parchi_pass_play_screen.dart`, `rmcs_pass_play_screen.dart`) and remaining game screens with `_adShownForRun` so interstitials ONLY trigger on genuine Game Over/Completion or intentional Back/Exit — Done: added `_adShownForRun` + `GameExitGuard` `isAdShownForRun`/`onMarkAdShown` across those 6 direct-trigger screens + `tower_hanoi_screen.dart` + `_isShowingInterstitial` lock in `AdService`.
- [x] Upgrade `lib/screens/games/tower_hanoi_screen.dart` to Progressive Multi-Ring Levels (Level 1: 3 rings → Level 5: 7 rings, `"LEVEL X (N RINGS)"` badge, `"LEVEL X CLEARED! +1 Level"` celebration banner, quick `3/4/5/6` jump pills, and `"Finish & Claim Score"` CTA) — Done.
- [x] Update `test/widget_test.dart` (ad re-entrancy guard + Tower of Hanoi multi-level progression), run `flutter analyze`, `flutter test`, and debug APK build, and document exact fixed files in `PROGRESS.md` — Done: `flutter analyze` (0 issues) and 11/11 test suites in `flutter test` passed. Fixed unguarded ad triggers & added `_adShownForRun` + `GameExitGuard` deduplication across `ad_service.dart`, `game_exit_guard.dart`, `number_connect_screen.dart`, `minesweeper_screen.dart`, `nonogram_screen.dart`, `vanishing_tictactoe_screen.dart`, `parchi_pass_play_screen.dart`, `rmcs_pass_play_screen.dart`, and `tower_hanoi_screen.dart`.


---

## 23. Package Rename (`com.secucorelabs.brainage`), Display Title (`Brain Age & Puzzles`) & Home Reorder
- [x] Update Android (`build.gradle.kts`, `AndroidManifest.xml`, `MainActivity.kt` in `com/secucorelabs/brainage`) & iOS (`project.pbxproj`, `Info.plist`) bundle ID to `com.secucorelabs.brainage` and display name to `Brain Age & Puzzles` — Done.
- [x] Update in-app titles (`main.dart`, `home_dashboard.dart`, `result_screen.dart`, `shareable_score_card.dart`) to `Brain Age & Puzzles` — Done.
- [x] Reorder `lib/screens/home_dashboard.dart` sections cleanly: 1. Railway CBAT Psycho Test Batteries (top) → 2. Brain Age, Memory & Logic Puzzles (middle) → 3. Party & Multiplayer Games (bottom) — Done.
- [x] Update `test/widget_test.dart`, run `flutter clean`, `flutter pub get`, `flutter analyze`, `flutter test`, and verify debug APK build (Verified: `flutter clean`, `flutter pub get`, `flutter analyze` passed with 0 issues, `flutter test` passed 11/11 tests, and `flutter build apk --debug` built `build/app/outputs/flutter-apk/app-debug.apk`)


---

## 24. App Launcher Icon (`com.secucorelabs.brainage` — Brain Age & Puzzles)
- [x] Generate `1024×1024` master neon brain & puzzle icon artwork at `assets/icon/app_icon.png` — Done (`1024×1024` PNG, RGB/no alpha).
- [x] Configure `flutter_launcher_icons` in `pubspec.yaml` (`android: "launcher_icon"`, `ios: true`, adaptive background `#0B1120`) — Done (`flutter_launcher_icons: ^0.13.1`, `remove_alpha_ios: true`).
- [x] Run `dart run flutter_launcher_icons` and verify generated Android & iOS icon assets + `AndroidManifest.xml` — Done (`android:icon="@mipmap/launcher_icon"`, adaptive `launcher_icon.xml`, `#0B1120` in `colors.xml`, and full iOS `AppIcon.appiconset` generated).
- [x] Verify with `flutter analyze`, `flutter test`, and `flutter build apk --debug` — Done (`flutter analyze` passed with 0 issues, `flutter test` passed 11/11 tests, and `flutter build apk --debug` built `build/app/outputs/flutter-apk/app-debug.apk`).


---

## 25. Android Release Signing (`android/app/build.gradle.kts` & `.gitignore`)
- [x] Configure `signingConfigs.create("release")` in `android/app/build.gradle.kts` loading `android/key.properties` and attach `signingConfigs.getByName("release")` to `buildTypes.getByName("release")` — Done.
- [x] Ensure `android/key.properties` and `*.jks` are listed in `.gitignore` — Done.
- [x] Verify release build signing (`flutter build apk --release`) and `flutter analyze` — Done (`flutter analyze` passed with 0 issues; `flutter build apk --release` built signed `build/app/outputs/flutter-apk/app-release.apk`).
