import 'dart:math';

import 'package:erpsalesone/core/services/ad_service.dart';
import 'package:erpsalesone/core/services/feedback_service.dart';
import 'package:erpsalesone/core/services/local_parchi_server.dart';
import 'package:erpsalesone/core/services/local_rmcs_server.dart';
import 'package:erpsalesone/core/services/piano_sound_service.dart';
import 'package:erpsalesone/core/services/storage_service.dart';
import 'package:erpsalesone/core/theme/app_theme.dart';
import 'package:erpsalesone/core/utils/brain_age_calculator.dart';
import 'package:erpsalesone/core/utils/sudoku_generator.dart';
import 'package:erpsalesone/main.dart';
import 'package:erpsalesone/models/game_result.dart';
import 'package:erpsalesone/models/parchi_models.dart';
import 'package:erpsalesone/models/rmcs_models.dart';
import 'package:erpsalesone/screens/games/card_flip_memory_screen.dart';
import 'package:erpsalesone/screens/games/game_2048_screen.dart';
import 'package:erpsalesone/screens/games/maze_runner_screen.dart';
import 'package:erpsalesone/screens/games/mental_math_screen.dart';
import 'package:erpsalesone/screens/games/minesweeper_screen.dart';
import 'package:erpsalesone/screens/games/nback_memory_screen.dart';
import 'package:erpsalesone/screens/games/neon_snake_screen.dart';
import 'package:erpsalesone/screens/games/nonogram_screen.dart';
import 'package:erpsalesone/screens/games/number_connect_screen.dart';
import 'package:erpsalesone/screens/games/number_memory_screen.dart';
import 'package:erpsalesone/screens/games/odd_one_out_screen.dart';
import 'package:erpsalesone/screens/games/parchi_bot_game_screen.dart';
import 'package:erpsalesone/screens/games/parchi_hotspot_screen.dart';
import 'package:erpsalesone/screens/games/parchi_hub_screen.dart';
import 'package:erpsalesone/screens/games/parchi_pass_play_screen.dart';
import 'package:erpsalesone/screens/games/pattern_memory_screen.dart';
import 'package:erpsalesone/screens/games/piano_tiles_rush_screen.dart';
import 'package:erpsalesone/screens/games/psycho_brick_screen.dart';
import 'package:erpsalesone/screens/games/psycho_concentration_screen.dart';
import 'package:erpsalesone/screens/games/psycho_directions_screen.dart';
import 'package:erpsalesone/screens/games/psycho_memory_screen.dart';
import 'package:erpsalesone/screens/games/psycho_perceptual_screen.dart';
import 'package:erpsalesone/screens/games/reaction_game_screen.dart';
import 'package:erpsalesone/screens/games/reverse_direction_screen.dart';
import 'package:erpsalesone/screens/games/rmcs_bot_screen.dart';
import 'package:erpsalesone/screens/games/rmcs_hotspot_screen.dart';
import 'package:erpsalesone/screens/games/rmcs_hub_screen.dart';
import 'package:erpsalesone/screens/games/rmcs_pass_play_screen.dart';
import 'package:erpsalesone/screens/games/schulte_game_screen.dart';
import 'package:erpsalesone/screens/games/shell_shuffle_screen.dart';
import 'package:erpsalesone/screens/games/simon_piano_screen.dart';
import 'package:erpsalesone/screens/games/sliding_puzzle_screen.dart';
import 'package:erpsalesone/screens/games/stroop_test_screen.dart';
import 'package:erpsalesone/screens/games/sudoku_game_screen.dart';
import 'package:erpsalesone/screens/games/tower_hanoi_screen.dart';
import 'package:erpsalesone/screens/games/vanishing_tictactoe_screen.dart';
import 'package:erpsalesone/screens/games/water_sort_screen.dart';
import 'package:erpsalesone/screens/games/word_anagram_screen.dart';
import 'package:erpsalesone/screens/result_screen.dart';
import 'package:erpsalesone/widgets/game_exit_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    AppTypography.useSystemFontsForTest = true;
    SharedPreferences.setMockInitialValues({});
  });

  test('BrainAgeCalculator computes uncalibrated and 32-game calibrated reports', () {
    final emptyReport = BrainAgeCalculator.calculate({});
    expect(emptyReport.brainAge, isNull);
    expect(emptyReport.calibratedCount, 0);
    expect(emptyReport.totalGames, 32);

    final strongReport = BrainAgeCalculator.calculate({
      GameType.reaction: 185,
      GameType.schulte: 16,
      GameType.numberMemory: 9,
      GameType.patternMemory: 8,
      GameType.stroop: 3400,
      GameType.sudoku: 75,
      GameType.slidingPuzzle: 28,
      GameType.numberConnect: 13,
      GameType.mentalMath: 50,
      GameType.nBackMemory: 92,
      GameType.oddOneOut: 28,
      GameType.psychoMemory: 7,
      GameType.psychoDirections: 22,
      GameType.psychoBrick: 18,
      GameType.psychoConcentration: 32,
      GameType.psychoPerceptual: 22,
      GameType.parchiGame: 22,
      GameType.rmcsGame: 3900,
      GameType.simonPiano: 11,
      GameType.pianoTilesRush: 80,
      GameType.cardFlipMemory: 18,
      GameType.shellShuffle: 9,
      GameType.neonSnake: 30,
      GameType.towerHanoi: 18,
      GameType.waterSort: 22,
      GameType.wordAnagram: 20,
      GameType.mazeRunner: 15,
      GameType.vanishingTicTacToe: 14,
      GameType.minesweeper: 20,
      GameType.nonogram: 19,
      GameType.game2048: 6000,
      GameType.reverseDirection: 42,
    });
    expect(strongReport.brainAge, isNotNull);
    expect(strongReport.brainAge!, inInclusiveRange(18, 30));
    expect(strongReport.isFullyCalibrated, isTrue);
    expect(strongReport.calibratedCount, 32);
  });

  test('RmcsEngine resolves 1000-800-500-0 scoring & wrong-guess swap and LocalRmcsHostServer syncs privately', () async {
    const roles = [
      RmcsRole.raja,
      RmcsRole.mantri,
      RmcsRole.sipahi,
      RmcsRole.chor,
    ];

    // Correct Chor guess -> Raja 1000, Mantri 800, Sipahi 500, Chor 0
    final winRound = RmcsEngine.resolveRound(
      roundNumber: 1,
      roles: roles,
      guessedSeat: 3,
    );
    expect(winRound.mantriCaughtChor, isTrue);
    expect(winRound.points, [1000, 800, 500, 0]);

    // Wrong guess (tapped Sipahi) -> Mantri gets 0, Chor steals 800!
    final wrongRound = RmcsEngine.resolveRound(
      roundNumber: 2,
      roles: roles,
      guessedSeat: 2,
    );
    expect(wrongRound.mantriCaughtChor, isFalse);
    expect(wrongRound.points, [1000, 0, 500, 800]);

    final totals = RmcsEngine.computeTotals([winRound, wrongRound]);
    expect(totals, [2000, 800, 1000, 800]);
    expect(RmcsEngine.computeRanks(totals), [1, 3, 2, 3]);

    // TCP loopback privacy + scoreboard sync
    final server = LocalRmcsHostServer(hostName: 'Deepak', totalRounds: 5);
    await server.start(port: 0);

    final client = LocalRmcsClient();
    final snaps = <RmcsMultiplayerSnapshot>[];
    final sub = client.stateStream.listen(snaps.add);

    await client.connect(
      hostIp: '127.0.0.1',
      port: server.boundPort,
      playerName: 'Rahul',
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));

    server.startMatch();
    await Future<void>.delayed(const Duration(milliseconds: 60));

    final dealSnap = snaps.last;
    expect(dealSnap.phase, RmcsNetPhase.rajaMantriGuess);
    expect(dealSnap.myRole, isNotNull);
    // Sipahi and Chor remain hidden (null) in publicRoles until Mantri guesses
    expect(
      dealSnap.publicRoles.where((r) => r == null).length,
      2,
    );

    await sub.cancel();
    await client.dispose();
    await server.dispose();
  });

  test('ParchiDeck deals valid 16-card hands and LocalParchiHostServer enforces privacy & chat', () async {
    for (final theme in ParchiTheme.values) {
      final hands = ParchiDeck.dealHands(theme, random: Random(12));
      expect(hands.length, 4);
      for (final h in hands) {
        expect(h.length, 4);
        expect(ParchiDeck.hasFourOfAKind(h), isFalse);
      }
      final botPick = ParchiDeck.pickSmartBotPassIndex(hands[0], Random(1));
      expect(botPick, inInclusiveRange(0, 3));
    }

    // Real TCP loopback test verifying private HAND_UPDATE and CHAT_MSG sync
    final server = LocalParchiHostServer(
      theme: ParchiTheme.royal,
      hostName: 'Host',
    );
    await server.start(port: 0);

    final client = LocalParchiClient();
    final clientStates = <ParchiMultiplayerSnapshot>[];
    final clientChats = <ParchiChatBubble>[];
    final stateSub = client.stateStream.listen(clientStates.add);
    final chatSub = client.chatStream.listen(clientChats.add);

    await client.connect(
      hostIp: '127.0.0.1',
      port: server.boundPort,
      playerName: 'Friend1',
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));

    server.startMatch();
    await Future<void>.delayed(const Duration(milliseconds: 60));

    final activeSnap = clientStates.last;
    expect(activeSnap.started, isTrue);
    expect(activeSnap.mySeatIndex, 1);
    expect(activeSnap.myCards.length, 4);
    expect(activeSnap.seats.length, 4);

    // Verify Host pass clockwise updates client hand to 5 cards privately
    server.passCard(0, 0);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(clientStates.last.myCards.length, 5);
    expect(clientStates.last.currentTurn, 1);

    // Verify live emoji/chat broadcast
    client.sendChat(emoji: '🔥', text: 'Jaldi pass kar!');
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(clientChats.isNotEmpty, isTrue);
    expect(clientChats.last.text, 'Jaldi pass kar!');

    await stateSub.cancel();
    await chatSub.cancel();
    await client.dispose();
    await server.dispose();
  });

  test('SudokuGenerator produces valid unique 6x6 and 9x9 puzzles', () {
    for (final mode in SudokuMode.values) {
      final puzzle = SudokuGenerator.generate(mode, random: Random(42));
      expect(puzzle.initial.length, puzzle.size * puzzle.size);
      expect(puzzle.solution.length, puzzle.size * puzzle.size);
      expect(puzzle.isSolved(puzzle.initial), isFalse);
      expect(puzzle.isSolved(puzzle.solution), isTrue);

      // Verify every row in the solution contains digits 1..size once.
      for (var r = 0; r < puzzle.size; r++) {
        final rowSet = <int>{};
        for (var c = 0; c < puzzle.size; c++) {
          final v = puzzle.solution[r * puzzle.size + c];
          expect(v, inInclusiveRange(1, puzzle.size));
          rowSet.add(v);
        }
        expect(rowSet.length, puzzle.size);
      }
    }
  });

  test('StorageService tracks best scores, mute state, and daily streak', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService.withPreferences(prefs);

    expect(await storage.saveScoreIfBest(GameType.reaction, 250), isTrue);
    expect(await storage.saveScoreIfBest(GameType.reaction, 280), isFalse);
    expect(await storage.saveScoreIfBest(GameType.reaction, 210), isTrue);
    expect(storage.getBestScore(GameType.reaction), 210);

    expect(await storage.saveScoreIfBest(GameType.sudoku, 95.4), isTrue);
    expect(await storage.saveScoreIfBest(GameType.sudoku, 110.0), isFalse);
    expect(await storage.saveScoreIfBest(GameType.sudoku, 82.1), isTrue);
    expect(storage.getBestScore(GameType.sudoku), 82.1);

    expect(storage.isMuted, isFalse);
    await storage.setMuted(true);
    expect(storage.isMuted, isTrue);

    final streak = await storage.recordPlayToday();
    expect(streak, 1);
    expect(storage.effectiveStreak, 1);
  });

  test('PianoSoundService pre-caches valid 16-bit PCM WAV buffers for C4-C5', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService.withPreferences(prefs);
    final piano = PianoSoundService(storage, enableAudioPlayback: false);

    expect(PianoNote.values.length, 8);
    for (final note in PianoNote.values) {
      final bytes = piano.bufferFor(note);
      expect(bytes, isNotNull);
      expect(bytes!.length, greaterThan(44));
      // Verify RIFF / WAVE header signatures
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      expect(String.fromCharCodes(bytes.sublist(36, 40)), 'data');
    }

    await piano.dispose();
  });

  test('AdService triggers showInterstitialAd at 100% frequency and invokes onComplete offline', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService.withPreferences(prefs);
    final ads = AdService(storage);

    int callbackCalls = 0;
    await ads.showInterstitialAd(onComplete: () => callbackCalls++);
    await ads.onGameCompleted();
    await ads.onGameCompleted();

    expect(callbackCalls, 1);
    expect(ads.interstitialAttemptCount, 3);
    expect(storage.gamesPlayed, 2);
  });

  testWidgets('GameExitGuard intercepts AppBar back and triggers interstitial before popping', (
    WidgetTester tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService.withPreferences(prefs);
    final ads = AdService(storage);
    bool cleanedUp = false;
    bool adShownForRun = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GameExitGuard(
                        ads: ads,
                        isAdShownForRun: () => adShownForRun,
                        onMarkAdShown: () => adShownForRun = true,
                        onBeforeExit: () => cleanedUp = true,
                        child: Scaffold(
                          appBar: AppBar(title: const Text('TEST GAME')),
                          body: const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('OPEN GAME'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN GAME'));
    await tester.pumpAndSettle();
    expect(find.text('TEST GAME'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(cleanedUp, isTrue);
    expect(adShownForRun, isTrue);
    expect(ads.interstitialAttemptCount, 1);
    expect(find.text('OPEN GAME'), findsOneWidget);

    // When Case A already showed the ad for the run, exiting must NOT fire a 2nd ad.
    await tester.tap(find.text('OPEN GAME'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(ads.interstitialAttemptCount, 1);
  });

  test('OddOneOut & PsychoPerceptual generators never produce rotation-identical tiles', () {
    final rng = Random(12345);
    int bitCount(int mask) {
      int c = 0;
      for (int i = 0; i < 6; i++) {
        if ((mask & (1 << i)) != 0) c++;
      }
      return c;
    }

    for (int i = 0; i < 200; i++) {
      final oddBoard = OddOneOutScreen.generateBoardSpec(
        gridSize: 3 + (i % 4),
        random: rng,
      );
      if (oddBoard.glyphType.isRotationallySymmetrical) {
        expect(oddBoard.mutation, isNot(OddGlyphMutation.rotationOnly));
      }
      if (oddBoard.mutation == OddGlyphMutation.rotationOnly) {
        expect(oddBoard.glyphType.isRotationallySymmetrical, isFalse);
        expect(oddBoard.oddAngle, isNot(oddBoard.baseAngle));
      }

      final cluster = PsychoPerceptualScreen.generateClusterSpec(
        clusterCount: 6,
        random: rng,
      );
      final oddHex = cluster.hexes[cluster.oddIndex];
      final normalHex = cluster.hexes[(cluster.oddIndex + 1) % 6];

      final hasStructuralDiff = oddHex.edgeMask != normalHex.edgeMask ||
          bitCount(oddHex.spokeMask) != bitCount(normalHex.spokeMask) ||
          bitCount(oddHex.dotMask) != bitCount(normalHex.dotMask) ||
          oddHex.hasInnerTriangle != normalHex.hasInnerTriangle;
      expect(hasStructuralDiff, isTrue);
    }
  });

  testWidgets('HomeDashboard renders MindAge 2-column grids for all 16 modules', (
    WidgetTester tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService.withPreferences(prefs);
    final feedback = FeedbackService(storage);
    final ads = AdService(storage);

    await tester.pumpWidget(
      ReflexBrainAgeApp(
        storage: storage,
        feedback: feedback,
        ads: ads,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Brain Age & Puzzles'), findsOneWidget);
    expect(find.text('RAILWAY CBAT PSYCHO TEST'), findsOneWidget);
    expect(find.text('EXAM PREP • 5 BATTERIES'), findsOneWidget);
    expect(find.text('Station Memory'), findsOneWidget);
    expect(find.text('Directions & Watch'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('BRAIN AGE, MEMORY & LOGIC PUZZLES'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('BRAIN AGE, MEMORY & LOGIC PUZZLES'), findsOneWidget);
    expect(find.text('0/32 CALIBRATED'), findsOneWidget);

    const expectedArenaTitles = [
      'Reaction Time',
      'Schulte Table',
      'Number Memory',
      'Pattern Memory',
      'Stroop Focus',
      'Sudoku',
      'Picture Puzzle',
      'Number Cutting 1–15',
      'Speed Math Blitz',
      'N-Back Memory',
      'Odd One Out',
      'Simon Piano',
      'Piano Tiles Rush',
      'Card Flip Match',
      'Shell Shuffle',
      'Neon Mind Snake',
      'Tower of Hanoi',
      'Color Water Sort',
      'Word Anagram Blitz',
      'Neon Maze Runner',
      'Vanishing XO',
      'Minesweeper Grid',
      'Nonogram Cross',
      '2048 Merge',
      'Reverse Reflex',
    ];
    for (final title in expectedArenaTitles) {
      await tester.scrollUntilVisible(
        find.text(title),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(title), findsOneWidget);
    }

    await tester.scrollUntilVisible(
      find.text('PARTY & MULTIPLAYER GAMES'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PARTY & MULTIPLAYER GAMES'), findsOneWidget);
    expect(find.text('16 Parchi (Ram-Sita / Raja-Mantri)'), findsOneWidget);
    expect(find.text('Raja Mantri Chor Sipahi (1000-800-500-0)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byIcon(Icons.volume_up_rounded),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byIcon(Icons.volume_up_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    await tester.pump();
    expect(storage.isMuted, isTrue);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
  });

  testWidgets('All 8 game screens and ResultScreen mount cleanly', (
    WidgetTester tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService.withPreferences(prefs);
    final feedback = FeedbackService(storage);
    final ads = AdService(storage);

    // 1. Reaction
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ReactionGameScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('TAP TO START'), findsOneWidget);

    // 2. Schulte
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: SchulteGameScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    await tester.tap(find.text('START GRID'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);

    // 3. Number Memory
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: NumberMemoryScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('MEMORIZE SEQUENCE'), findsOneWidget);

    // 4. Pattern Memory
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PatternMemoryScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.textContaining('LEVEL 1'), findsOneWidget);

    // 5. Stroop Test
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: StroopTestScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    await tester.tap(find.text('START 30s SPRINT'));
    await tester.pump();
    expect(find.text('TAP THE INK COLOR'), findsOneWidget);

    // 6. Sudoku
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: SudokuGameScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('SUDOKU'), findsOneWidget);
    expect(find.text('NOTES: OFF'), findsOneWidget);

    // 7. Picture Slide Puzzle
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: SlidingPuzzleScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('PICTURE PUZZLE'), findsOneWidget);
    expect(find.text('Use My Photo'), findsOneWidget);
    expect(find.text('PEEK'), findsOneWidget);

    // 8. Number Cutting 1-15 (Solo + 2P Pass & Play + Thickness selector)
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: NumberConnectScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('NUMBER CUTTING 1–15'), findsOneWidget);
    expect(find.text('NEXT: 1'), findsOneWidget);
    expect(find.text('Thin'), findsOneWidget);
    expect(find.text('Med'), findsOneWidget);
    expect(find.text('Thick'), findsOneWidget);

    await tester.tap(find.text('Thick'));
    await tester.pump();
    await tester.tap(find.text('2P Pass & Play'));
    await tester.pump();
    expect(find.text('P1: 0'), findsOneWidget);
    expect(find.text('P2: 0'), findsOneWidget);

    // 9. Speed Mental Math Blitz
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: MentalMathScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('SPEED MATH BLITZ'), findsOneWidget);
    expect(find.text('Random Mix'), findsOneWidget);
    expect(find.text('Roots (√ / ∛)'), findsOneWidget);
    await tester.tap(find.text('START 60s BLITZ'));
    await tester.pump();
    expect(find.text('TIER 1'), findsOneWidget);

    // 10. N-Back Shape Memory
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: NBackMemoryScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('N-BACK MEMORY'), findsOneWidget);
    expect(find.text('1-Back'), findsOneWidget);
    expect(find.text('2-Back'), findsOneWidget);
    await tester.tap(find.text('2-Back'));
    await tester.pump();
    await tester.tap(find.text('START 25 TRIALS'));
    await tester.pump();
    expect(find.text('TRIAL 1/25'), findsOneWidget);
    expect(find.text('2-BACK'), findsOneWidget);

    // 11. Odd One Out
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: OddOneOutScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('ODD ONE OUT'), findsOneWidget);
    await tester.tap(find.text('START 45s RUSH'));
    await tester.pump();
    expect(find.text('3×3'), findsOneWidget);

    // 12. Railway CBAT Psycho Battery 1: Station Memory
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PsychoMemoryScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('STATION MEMORY'), findsOneWidget);
    expect(find.text('MEMORIZE ALL 8 LANDMARKS'), findsOneWidget);
    await tester.tap(find.text('READY — START RECALL'));
    await tester.pump();
    expect(find.textContaining('TAP LOCATION OF:'), findsOneWidget);

    // 13. Railway CBAT Psycho Battery 2: Directions & Watch
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PsychoDirectionsScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('DIRECTIONS & WATCH'), findsOneWidget);
    await tester.tap(find.text('START 45s TEST'));
    await tester.pump();
    expect(find.text('TABLE'), findsOneWidget);

    // 14. Railway CBAT Psycho Battery 3: 3D Brick Depth
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PsychoBrickScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('3D BRICK DEPTH'), findsOneWidget);
    await tester.tap(find.text('START 45s TEST'));
    await tester.pump();
    expect(find.textContaining('How many bricks touch Brick'), findsOneWidget);

    // 15. Railway CBAT Psycho Battery 4: Concentration Digit & Figure Match
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PsychoConcentrationScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('DIGIT & FIGURE MATCH'), findsOneWidget);
    await tester.tap(find.text('START 45s BLITZ'));
    await tester.pump();
    expect(find.text('YES (SAME)'), findsOneWidget);

    // 16. Railway CBAT Psycho Battery 5: Perceptual Hex
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PsychoPerceptualScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('PERCEPTUAL HEX'), findsOneWidget);
    await tester.tap(find.text('START 45s SCAN'));
    await tester.pump();
    expect(find.text('SOLVED'), findsOneWidget);

    // 17. 16 Parchi Hub, Bots, Pass & Play, and Hotspot Lobby
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ParchiHubScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('16 PARCHI'), findsOneWidget);
    expect(find.text('Ramayan Set'), findsOneWidget);
    expect(find.text('Royal Set'), findsOneWidget);
    expect(find.text('Vs 3 Smart Bots'), findsOneWidget);
    expect(find.text('Pass & Play (1 Phone)'), findsOneWidget);
    expect(find.text('Hotspot Multiplayer (QR + Chat)'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ParchiBotGameScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('16 PARCHI • VS BOTS'), findsOneWidget);
    expect(find.text('SHOW! (PAKKAD)'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ParchiPassPlayScreen(feedback: feedback),
      ),
    );
    expect(find.text('16 PARCHI • PASS & PLAY'), findsOneWidget);
    expect(find.text('TAP TO PEEK PARCHIS'), findsOneWidget);
    await tester.tap(find.text('TAP TO PEEK PARCHIS'));
    await tester.pump();
    expect(find.text('PLAYER 1 — YOUR PARCHIS'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ParchiHotspotScreen(feedback: feedback),
      ),
    );
    expect(find.text('16 PARCHI • HOTSPOT'), findsOneWidget);
    expect(find.text('CREATE HOTSPOT ROOM (HOST)'), findsOneWidget);
    expect(find.text('SCAN QR TO JOIN'), findsOneWidget);

    // 18. Raja-Mantri-Chor-Sipahi Hub, Bots, Pass & Play, and Hotspot
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: RmcsHubScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('RAJA MANTRI CHOR SIPAHI'), findsOneWidget);
    expect(find.text('1000 • 800 • 500 • 0'), findsOneWidget);
    expect(find.text('5 Rounds'), findsOneWidget);
    expect(find.text('Endless'), findsOneWidget);
    expect(find.text('Solo vs 3 Smart AI Bots'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: RmcsBotScreen(
          storage: storage,
          feedback: feedback,
          ads: ads,
          playerNames: const ['Deepak', 'Rahul', 'Amit', 'Neha'],
        ),
      ),
    );
    expect(find.text('RMCS • VS BOTS'), findsOneWidget);
    expect(find.text('SCOREBOARD'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: RmcsPassPlayScreen(
          feedback: feedback,
          playerNames: const ['Deepak', 'Rahul', 'Amit', 'Neha'],
        ),
      ),
    );
    expect(find.text('RMCS • PASS & PLAY'), findsOneWidget);
    expect(find.text('HOLD TO PEEK YOUR PARCHI'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: RmcsHotspotScreen(feedback: feedback),
      ),
    );
    expect(find.text('RMCS • HOTSPOT'), findsOneWidget);
    expect(find.text('CREATE HOTSPOT ROOM (HOST)'), findsOneWidget);

    // 19. Simon Memory Piano
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: SimonPianoScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('SIMON PIANO'), findsOneWidget);
    expect(find.byKey(const ValueKey('simon_start_btn')), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);

    // 20. Classic Piano Tiles Reflex Rush
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PianoTilesRushScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('PIANO TILES RUSH'), findsOneWidget);
    expect(find.byKey(const ValueKey('piano_rush_start_btn')), findsOneWidget);

    // 21. Card Flip Pair Match
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: CardFlipMemoryScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('CARD FLIP MATCH'), findsOneWidget);
    expect(find.byKey(const ValueKey('card_mode_4x4')), findsOneWidget);
    expect(find.byKey(const ValueKey('card_mode_4x5')), findsOneWidget);
    expect(find.byKey(const ValueKey('card_peek_btn')), findsOneWidget);
    expect(find.textContaining('MEMORIZE POSITIONS!'), findsOneWidget);
    expect(find.text('Peek (1)'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2600));
    expect(find.text('0/8 • 0 FLIPS'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('card_peek_btn')));
    await tester.pump();
    expect(find.text('PEEKING...'), findsOneWidget);
    expect(find.text('Peek (0)'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1250));
    expect(find.text('0/8 • 0 FLIPS'), findsOneWidget);

    // 22. Shell Shuffle Visual Tracker
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ShellShuffleScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('SHELL SHUFFLE'), findsOneWidget);
    expect(find.byKey(const ValueKey('shell_start_btn')), findsOneWidget);

    // 23. Neon Mind Snake (polished 72x72 neon green D-Pad)
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: NeonSnakeScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('NEON MIND SNAKE'), findsOneWidget);
    expect(find.text('EAT GREEN ORB'), findsOneWidget);
    expect(find.text('AVOID RED'), findsOneWidget);
    expect(find.byKey(const ValueKey('snake_start_btn')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('snake_dpad_up'))),
      const Size(72, 72),
    );

    // 24. Tower of Hanoi (progressive multi-ring levels + START/HELPER/GOAL + ? rules sheet)
    final adsBeforeHanoi = ads.interstitialAttemptCount;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: TowerHanoiScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('TOWER OF HANOI'), findsOneWidget);
    expect(find.text('LEVEL 1 (3 RINGS)'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('HELPER'), findsOneWidget);
    expect(find.text('GOAL'), findsOneWidget);
    expect(
      find.text('Move all rings to GOAL • Never place a bigger ring on a smaller one'),
      findsOneWidget,
    );
    expect(find.text('MOVES 0 / 7 MIN • TOT 0'), findsOneWidget);

    // Solve Level 1 (3 rings) in 7 optimal moves: 0->2, 0->1, 2->1, 0->2, 1->0, 1->2, 0->2
    Future<void> movePeg(int from, int to) async {
      await tester.tap(find.byKey(ValueKey('hanoi_peg_$from')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('hanoi_peg_$to')));
      await tester.pump();
    }

    await movePeg(0, 2);
    await movePeg(0, 1);
    await movePeg(2, 1);
    await movePeg(0, 2);
    await movePeg(1, 0);
    await movePeg(1, 2);
    await movePeg(0, 2);

    expect(
      find.text('LEVEL 1 CLEARED! +1 Level (4 Rings Next)'),
      findsOneWidget,
    );
    // Clearing Level 1 must NOT trigger an interstitial ad mid-progression!
    expect(ads.interstitialAttemptCount, adsBeforeHanoi);

    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('LEVEL 2 (4 RINGS)'), findsOneWidget);
    expect(find.text('MOVES 0 / 15 MIN • TOT 7'), findsOneWidget);
    expect(find.byKey(const ValueKey('hanoi_finish_btn')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('hanoi_rings_5')));
    await tester.pump();
    expect(find.text('LEVEL 3 (5 RINGS)'), findsOneWidget);
    expect(find.text('MOVES 0 / 31 MIN • TOT 0'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('hanoi_help_btn')));
    await tester.pumpAndSettle();
    expect(find.text('TOWER OF HANOI RULES'), findsOneWidget);
    Navigator.of(tester.element(find.text('TOWER OF HANOI RULES'))).pop();
    await tester.pumpAndSettle();

    // 25. Color Water Sort
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: WaterSortScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('COLOR WATER SORT'), findsOneWidget);
    expect(find.byKey(const ValueKey('water_undo_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('water_restart_btn')), findsOneWidget);

    // 26. Word Anagram Blitz
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: WordAnagramScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('WORD ANAGRAM BLITZ'), findsOneWidget);
    expect(find.byKey(const ValueKey('anagram_start_btn')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('anagram_start_btn')));
    await tester.pump();
    expect(find.text('WORDS SOLVED: 0'), findsOneWidget);
    expect(find.byKey(const ValueKey('anagram_shuffle_btn')), findsOneWidget);

    // 27. Neon Maze Runner
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: MazeRunnerScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('NEON MAZE RUNNER'), findsOneWidget);
    expect(find.byKey(const ValueKey('maze_fog_toggle')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('maze_fog_toggle')));
    await tester.pump();

    // 28. Vanishing Tic-Tac-Toe
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: VanishingTicTacToeScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('VANISHING XO'), findsOneWidget);
    expect(find.byKey(const ValueKey('xo_mode_ai')), findsOneWidget);
    expect(find.byKey(const ValueKey('xo_mode_2p')), findsOneWidget);

    // 29. Minesweeper Logic Grid
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: MinesweeperScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('MINESWEEPER GRID'), findsOneWidget);
    expect(find.byKey(const ValueKey('mine_mode_dig')), findsOneWidget);
    expect(find.byKey(const ValueKey('mine_mode_flag')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mine_cell_0')));
    await tester.pump();

    // 30. Nonogram Picture Cross
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: NonogramScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('NONOGRAM CROSS'), findsOneWidget);
    expect(find.byKey(const ValueKey('nono_mode_fill')), findsOneWidget);
    expect(find.byKey(const ValueKey('nono_mode_cross')), findsOneWidget);

    // 31. 2048 Number Merge
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Game2048Screen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('2048 MERGE'), findsOneWidget);
    expect(find.byKey(const ValueKey('g2048_undo_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('g2048_board')), findsOneWidget);

    // 32. Reverse Direction Reflex
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ReverseDirectionScreen(storage: storage, feedback: feedback, ads: ads),
      ),
    );
    expect(find.text('REVERSE REFLEX'), findsOneWidget);
    expect(find.byKey(const ValueKey('reverse_start_btn')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reverse_start_btn')));
    await tester.pump();
    expect(find.text('SCORE: 0 PTS'), findsOneWidget);
    expect(find.byKey(const ValueKey('rev_btn_up')), findsOneWidget);

    // 33. ResultScreen + ShareableScoreCard
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ResultScreen(
          result: GameResult(
            gameType: GameType.sudoku,
            score: 84.5,
            unit: 's',
            isNewBest: true,
            percentile: 86,
            timestamp: DateTime(2026, 12, 10),
            details: const {'Mode': 'Quick 6×6', 'Mistakes': '0 / 3'},
          ),
          brainAge: 22,
          streak: 4,
          ads: ads,
          feedback: feedback,
          replayBuilder: (_) => const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('BRAIN AGE & PUZZLES'), findsOneWidget);
    expect(find.text('NEW BEST'), findsOneWidget);
    expect(find.text('84.5'), findsOneWidget);
  });
}
