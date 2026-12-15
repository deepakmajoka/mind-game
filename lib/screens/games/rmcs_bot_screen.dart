import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../models/rmcs_models.dart';
import '../../widgets/game_exit_guard.dart';
import '../../widgets/rmcs_scoreboard_sheet.dart';
import '../result_screen.dart';

enum _BotRmcsPhase {
  tossing,
  mantriGuess,
  roundResolved,
}

/// Mode 1: Solo Raja-Mantri-Chor-Sipahi (1000-800-500-0) vs 3 AI Bots.
class RmcsBotScreen extends StatefulWidget {
  const RmcsBotScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
    required this.playerNames,
    this.totalRounds = 5,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;
  final List<String> playerNames;
  final int? totalRounds;

  @override
  State<RmcsBotScreen> createState() => _RmcsBotScreenState();
}

class _RmcsBotScreenState extends State<RmcsBotScreen> {
  final math.Random _random = math.Random();
  Timer? _phaseTimer;

  final List<RmcsRoundRecord> _history = [];
  int _roundNumber = 0;
  late List<RmcsRole> _roles;
  _BotRmcsPhase _phase = _BotRmcsPhase.tossing;
  RmcsRoundRecord? _lastRecord;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _startNextRound();
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    super.dispose();
  }

  void _startNextRound() {
    _phaseTimer?.cancel();
    _roundNumber++;
    _roles = RmcsEngine.dealRoles(random: _random);
    _lastRecord = null;

    setState(() => _phase = _BotRmcsPhase.tossing);

    _phaseTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      widget.feedback.selection();
      setState(() => _phase = _BotRmcsPhase.mantriGuess);

      final mantriSeat = _roles.indexOf(RmcsRole.mantri);
      if (mantriSeat != 0) {
        _scheduleBotGuess();
      }
    });
  }

  void _scheduleBotGuess() {
    _phaseTimer?.cancel();
    _phaseTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || _phase != _BotRmcsPhase.mantriGuess) return;
      final hiddenSeats = <int>[];
      for (var i = 0; i < 4; i++) {
        if (_roles[i] == RmcsRole.sipahi || _roles[i] == RmcsRole.chor) {
          hiddenSeats.add(i);
        }
      }
      final picked = hiddenSeats[_random.nextInt(hiddenSeats.length)];
      _resolveGuess(picked);
    });
  }

  void _resolveGuess(int guessedSeat) {
    if (_phase != _BotRmcsPhase.mantriGuess) return;
    final record = RmcsEngine.resolveRound(
      roundNumber: _roundNumber,
      roles: _roles,
      guessedSeat: guessedSeat,
    );
    _history.add(record);
    _lastRecord = record;

    if (record.mantriCaughtChor) {
      widget.feedback.success();
    } else {
      widget.feedback.error();
    }

    setState(() => _phase = _BotRmcsPhase.roundResolved);
  }

  bool get _isFinalRound =>
      widget.totalRounds != null && _roundNumber >= widget.totalRounds!;

  Future<void> _finishMatch() async {
    if (_finishing || _history.isEmpty) return;
    _finishing = true;
    _phaseTimer?.cancel();

    final totals = RmcsEngine.computeTotals(_history);
    final ranks = RmcsEngine.computeRanks(totals);
    final humanTotal = totals[0].toDouble();
    final humanRank = RmcsEngine.rankLabel(ranks[0]);

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.rmcsGame,
      score: humanTotal,
      details: {
        'Rounds': '$_roundNumber',
        'Rank': humanRank,
        'Mode': 'Vs 3 AI Bots',
        'Top Score': '${totals.reduce(math.max)} pts',
      },
      replayBuilder: (_) => RmcsBotScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
        playerNames: widget.playerNames,
        totalRounds: widget.totalRounds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totals = RmcsEngine.computeTotals(_history);
    final ranks = RmcsEngine.computeRanks(totals);
    final roundLabel = widget.totalRounds != null
        ? 'ROUND $_roundNumber / ${widget.totalRounds}'
        : 'ROUND $_roundNumber (ENDLESS)';

    final mantriSeat = _roles.indexOf(RmcsRole.mantri);
    final rajaSeat = _roles.indexOf(RmcsRole.raja);
    final humanIsMantri = mantriSeat == 0;

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () => _phaseTimer?.cancel(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('RMCS • VS BOTS'),
        actions: [
          if (widget.totalRounds == null && _history.isNotEmpty)
            TextButton(
              onPressed: _finishMatch,
              child: Text(
                'END',
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neonGold,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          child: Column(
            children: [
              RmcsCompactScoreBar(
                playerNames: widget.playerNames,
                history: _history,
                roundLabel: roundLabel,
              ),
              const SizedBox(height: 10),
              _StatusCallout(
                phase: _phase,
                rajaName: widget.playerNames[rajaSeat],
                mantriName: widget.playerNames[mantriSeat],
                humanIsMantri: humanIsMantri,
                lastRecord: _lastRecord,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 4,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.96,
                  ),
                  itemBuilder: (context, seat) {
                    final role = _roles[seat];
                    final isRajaOrMantri =
                        role == RmcsRole.raja || role == RmcsRole.mantri;
                    final isRevealed = switch (_phase) {
                      _BotRmcsPhase.tossing => false,
                      _BotRmcsPhase.mantriGuess => isRajaOrMantri || seat == 0,
                      _BotRmcsPhase.roundResolved => true,
                    };
                    final canTapTarget = _phase == _BotRmcsPhase.mantriGuess &&
                        humanIsMantri &&
                        !isRajaOrMantri;

                    return RmcsParchiCard(
                      playerName: seat == 0
                          ? '${widget.playerNames[seat]} (You)'
                          : widget.playerNames[seat],
                      role: role,
                      isRevealed: isRevealed,
                      totalScore: totals[seat],
                      roundPoints: _lastRecord?.points[seat],
                      selectableTarget: canTapTarget,
                      isLeader: ranks[seat] == 1 && totals[seat] > 0,
                      isBot: seat != 0,
                      badgeText: _phase == _BotRmcsPhase.mantriGuess
                          ? (role == RmcsRole.raja
                              ? 'Mera Mantri Kaun?'
                              : role == RmcsRole.mantri
                                  ? 'Main Mantri Hoon!'
                                  : seat == 0
                                      ? 'YOUR SECRET ROLE'
                                      : null)
                          : null,
                      onTap: canTapTarget
                          ? () {
                              widget.feedback.tap();
                              _resolveGuess(seat);
                            }
                          : null,
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              if (_phase == _BotRmcsPhase.roundResolved)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      widget.feedback.tap();
                      if (_isFinalRound) {
                        _finishMatch();
                      } else {
                        _startNextRound();
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _isFinalRound
                          ? AppColors.neonGold
                          : AppColors.neonCyan,
                      foregroundColor: AppColors.background,
                    ),
                    icon: Icon(
                      _isFinalRound
                          ? Icons.emoji_events_rounded
                          : Icons.arrow_forward_rounded,
                    ),
                    label: Text(
                      _isFinalRound ? 'FINISH & VIEW RESULT' : 'NEXT ROUND',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _StatusCallout extends StatelessWidget {
  const _StatusCallout({
    required this.phase,
    required this.rajaName,
    required this.mantriName,
    required this.humanIsMantri,
    required this.lastRecord,
  });

  final _BotRmcsPhase phase;
  final String rajaName;
  final String mantriName;
  final bool humanIsMantri;
  final RmcsRoundRecord? lastRecord;

  @override
  Widget build(BuildContext context) {
    String text;
    Color accent;

    switch (phase) {
      case _BotRmcsPhase.tossing:
        text = 'Shuffling & tossing 4 folded parchis onto the table...';
        accent = AppColors.neonGold;
      case _BotRmcsPhase.mantriGuess:
        text = humanIsMantri
            ? '$rajaName: "Mera Mantri Kaun?" — Tap a hidden bot to catch CHOR!'
            : '$rajaName: "Mera Mantri Kaun?" • $mantriName is thinking...';
        accent = humanIsMantri ? AppColors.neonMagenta : AppColors.neonCyan;
      case _BotRmcsPhase.roundResolved:
        final caught = lastRecord?.mantriCaughtChor ?? false;
        text = caught
            ? '$mantriName caught the CHOR! (+800 secured)'
            : '$mantriName guessed SIPAHI! Chor stole +800!';
        accent = caught ? AppColors.neonMint : AppColors.neonMagenta;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypography.mono(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: accent,
        ),
      ),
    );
  }
}
