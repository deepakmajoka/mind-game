import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/parchi_models.dart';
import '../../widgets/game_exit_guard.dart';
import '../../widgets/parchi_card_widget.dart';

/// Mode 2: 16 Parchi Pass & Play for 4 friends on a single phone with a privacy curtain.
class ParchiPassPlayScreen extends StatefulWidget {
  const ParchiPassPlayScreen({
    super.key,
    required this.feedback,
    this.ads,
    this.theme = ParchiTheme.ramayan,
  });

  final FeedbackService feedback;
  final AdService? ads;
  final ParchiTheme theme;

  @override
  State<ParchiPassPlayScreen> createState() => _ParchiPassPlayScreenState();
}

class _ParchiPassPlayScreenState extends State<ParchiPassPlayScreen> {
  static const List<String> _playerNames = [
    'Player 1',
    'Player 2',
    'Player 3',
    'Player 4',
  ];

  Timer? _cooldownTimer;

  late List<List<ParchiCard>> _hands;
  int _currentTurn = 0;
  bool _isRevealed = false;
  int _passes = 0;
  int _cooldownSeconds = 0;
  int? _winnerSeat;
  bool _adShownForRun = false;

  @override
  void initState() {
    super.initState();
    _startNewRound();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startNewRound() {
    _cooldownTimer?.cancel();
    setState(() {
      _hands = ParchiDeck.dealHands(widget.theme);
      _currentTurn = 0;
      _isRevealed = false;
      _passes = 0;
      _cooldownSeconds = 0;
      _winnerSeat = null;
      _adShownForRun = false;
    });
  }

  bool _hasFourMatching(List<ParchiCard> hand) {
    final counts = <String, int>{};
    for (final c in hand) {
      final next = (counts[c.character] ?? 0) + 1;
      counts[c.character] = next;
      if (next >= 4) return true;
    }
    return false;
  }

  void _revealHand() {
    widget.feedback.tap();
    setState(() => _isRevealed = true);
  }

  void _passCard(int cardIndex) {
    if (!_isRevealed || _winnerSeat != null) return;
    widget.feedback.tap();

    final card = _hands[_currentTurn].removeAt(cardIndex);
    final nextSeat = (_currentTurn + 1) % 4;
    _hands[nextSeat].add(card);

    setState(() {
      _passes++;
      _currentTurn = nextSeat;
      _isRevealed = false; // Immediately re-lock privacy curtain!
      _cooldownSeconds = 0;
    });
    _cooldownTimer?.cancel();
  }

  void _onShowPressed() {
    if (!_isRevealed || _winnerSeat != null || _cooldownSeconds > 0) return;

    if (_hasFourMatching(_hands[_currentTurn])) {
      _cooldownTimer?.cancel();
      widget.feedback.newBest();
      if (!_adShownForRun) {
        _adShownForRun = true;
        unawaited(widget.ads?.showInterstitialAd() ?? Future<void>.value());
      }
      setState(() => _winnerSeat = _currentTurn);
    } else {
      widget.feedback.error();
      _cooldownTimer?.cancel();
      setState(() => _cooldownSeconds = 3);
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          _cooldownSeconds--;
          if (_cooldownSeconds <= 0) timer.cancel();
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameExitGuard(
      ads: widget.ads,
      isAdShownForRun: () => _adShownForRun,
      onMarkAdShown: () => _adShownForRun = true,
      onBeforeExit: () => _cooldownTimer?.cancel(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('16 PARCHI • PASS & PLAY'),
          actions: [
            IconButton(
              tooltip: 'New Deal',
              onPressed: () {
                widget.feedback.tap();
                _startNewRound();
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: _winnerSeat != null
                ? _buildWinnerReveal()
                : _isRevealed
                    ? _buildActivePlayerHand()
                    : _buildPrivacyCurtain(),
          ),
        ),
      ),
    );
  }

  Widget _buildPrivacyCurtain() {
    final activeName = _playerNames[_currentTurn];
    return Column(
      children: [
        _TurnScoreStrip(
          hands: _hands,
          currentTurn: _currentTurn,
          passes: _passes,
        ),
        const SizedBox(height: 16),
        Expanded(
          child: GestureDetector(
            onTap: _revealHand,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: AppColors.neonCyan.withValues(alpha: 0.6),
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 78,
                    height: 78,
                    decoration: BoxDecoration(
                      color: AppColors.neonCyan.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.neonCyan),
                    ),
                    child: const Icon(
                      Icons.visibility_off_rounded,
                      size: 38,
                      color: AppColors.neonCyan,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'PASS PHONE TO',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    activeName.toUpperCase(),
                    style: AppTypography.display(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: AppColors.neonCyan,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Make sure other friends are not looking, then tap below to peek your parchis.',
                    textAlign: TextAlign.center,
                    style: AppTypography.display(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 26),
                  FilledButton.icon(
                    onPressed: _revealHand,
                    icon: const Icon(Icons.visibility_rounded),
                    label: const Text('TAP TO PEEK PARCHIS'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActivePlayerHand() {
    final hand = _hands[_currentTurn];
    final canWin = _hasFourMatching(hand);
    final nextName = _playerNames[(_currentTurn + 1) % 4];

    return Column(
      children: [
        _TurnScoreStrip(
          hands: _hands,
          currentTurn: _currentTurn,
          passes: _passes,
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: canWin
                    ? AppColors.neonGold
                    : AppColors.neonCyan.withValues(alpha: 0.4),
                width: 1.8,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${_playerNames[_currentTurn].toUpperCase()} — YOUR PARCHIS',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: canWin ? AppColors.neonGold : AppColors.neonCyan,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  canWin
                      ? 'You have 4 of a kind! Tap SHOW! or pass.'
                      : 'Tap or swipe up 1 parchi to pass clockwise to $nextName.',
                  textAlign: TextAlign.center,
                  style: AppTypography.display(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 136,
                  child: Row(
                    children: [
                      for (var i = 0; i < hand.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: ParchiCardView(
                            card: hand[i],
                            enabled: true,
                            compact: hand.length >= 5,
                            onPass: () => _passCard(i),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ParchiShowButton(
          canWin: canWin,
          cooldownSeconds: _cooldownSeconds,
          onPressed: _onShowPressed,
        ),
      ],
    );
  }

  Widget _buildWinnerReveal() {
    final winnerName = _playerNames[_winnerSeat!];
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.neonGold.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.neonGold, width: 1.8),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.emoji_events_rounded,
                size: 46,
                color: AppColors.neonGold,
              ),
              const SizedBox(height: 6),
              Text(
                '$winnerName WINS!',
                style: AppTypography.display(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neonGold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Completed in $_passes passes • ${widget.theme.label}',
                style: AppTypography.mono(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: ListView.separated(
            itemCount: 4,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, seat) {
              final isWinner = seat == _winnerSeat;
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isWinner ? AppColors.neonGold : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      _playerNames[seat],
                      style: AppTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isWinner
                            ? AppColors.neonGold
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        alignment: WrapAlignment.end,
                        children: _hands[seat].map((c) {
                          final color = ParchiCard.colorFor(c.character);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              c.character,
                              style: AppTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: color,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () {
              widget.feedback.tap();
              _startNewRound();
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neonGold,
              foregroundColor: AppColors.background,
            ),
            icon: const Icon(Icons.replay_rounded),
            label: const Text('PLAY AGAIN'),
          ),
        ),
      ],
    );
  }
}

class _TurnScoreStrip extends StatelessWidget {
  const _TurnScoreStrip({
    required this.hands,
    required this.currentTurn,
    required this.passes,
  });

  final List<List<ParchiCard>> hands;
  final int currentTurn;
  final int passes;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(4, (i) {
        final active = i == currentTurn;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: active
                  ? AppColors.neonCyan.withValues(alpha: 0.15)
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? AppColors.neonCyan : AppColors.border,
              ),
            ),
            child: Column(
              children: [
                Text(
                  'P${i + 1}',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: active ? AppColors.neonCyan : AppColors.textSecondary,
                  ),
                ),
                Text(
                  '${hands[i].length} cards',
                  style: AppTypography.mono(
                    fontSize: 9,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
