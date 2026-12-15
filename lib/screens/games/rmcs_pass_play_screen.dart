import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/rmcs_models.dart';
import '../../widgets/game_exit_guard.dart';
import '../../widgets/rmcs_scoreboard_sheet.dart';

enum _PassPlayPhase {
  privacyPeek,
  mantriGuess,
  roundResolved,
  matchPodium,
}

/// Mode 2: 4-Friend Pass & Play on 1 Device with Hold-to-Peek Privacy Curtain.
class RmcsPassPlayScreen extends StatefulWidget {
  const RmcsPassPlayScreen({
    super.key,
    required this.feedback,
    required this.playerNames,
    this.ads,
    this.totalRounds = 5,
  });

  final FeedbackService feedback;
  final AdService? ads;
  final List<String> playerNames;
  final int? totalRounds;

  @override
  State<RmcsPassPlayScreen> createState() => _RmcsPassPlayScreenState();
}

class _RmcsPassPlayScreenState extends State<RmcsPassPlayScreen> {
  final List<RmcsRoundRecord> _history = [];
  int _roundNumber = 0;
  late List<RmcsRole> _roles;

  _PassPlayPhase _phase = _PassPlayPhase.privacyPeek;
  int _peekSeat = 0;
  bool _isHoldingPeek = false;
  bool _hasPeekedCurrent = false;
  RmcsRoundRecord? _lastRecord;
  bool _adShownForRun = false;

  @override
  void initState() {
    super.initState();
    _startNewRound();
  }

  void _startNewRound() {
    _roundNumber++;
    _roles = RmcsEngine.dealRoles();
    _peekSeat = 0;
    _isHoldingPeek = false;
    _hasPeekedCurrent = false;
    _lastRecord = null;
    setState(() => _phase = _PassPlayPhase.privacyPeek);
  }

  void _advancePeekPlayer() {
    widget.feedback.tap();
    if (_peekSeat + 1 < 4) {
      setState(() {
        _peekSeat++;
        _isHoldingPeek = false;
        _hasPeekedCurrent = false;
      });
    } else {
      widget.feedback.success();
      setState(() {
        _isHoldingPeek = false;
        _phase = _PassPlayPhase.mantriGuess;
      });
    }
  }

  void _onMantriTapSuspect(int seat) {
    if (_phase != _PassPlayPhase.mantriGuess) return;
    final record = RmcsEngine.resolveRound(
      roundNumber: _roundNumber,
      roles: _roles,
      guessedSeat: seat,
    );
    _history.add(record);
    _lastRecord = record;

    if (record.mantriCaughtChor) {
      widget.feedback.success();
    } else {
      widget.feedback.error();
    }

    setState(() => _phase = _PassPlayPhase.roundResolved);
  }

  bool get _isFinalRound =>
      widget.totalRounds != null && _roundNumber >= widget.totalRounds!;

  void _restartMatch() {
    widget.feedback.tap();
    _history.clear();
    _roundNumber = 0;
    _adShownForRun = false;
    _startNewRound();
  }

  @override
  Widget build(BuildContext context) {
    final roundLabel = widget.totalRounds != null
        ? 'ROUND $_roundNumber / ${widget.totalRounds}'
        : 'ROUND $_roundNumber (ENDLESS)';

    return GameExitGuard(
      ads: widget.ads,
      isAdShownForRun: () => _adShownForRun,
      onMarkAdShown: () => _adShownForRun = true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('RMCS • PASS & PLAY'),
          actions: [
            if (widget.totalRounds == null && _history.isNotEmpty)
              TextButton(
                onPressed: () {
                  if (!_adShownForRun) {
                    _adShownForRun = true;
                    unawaited(widget.ads?.showInterstitialAd() ?? Future<void>.value());
                  }
                  setState(() => _phase = _PassPlayPhase.matchPodium);
                },
                child: Text(
                  'FINISH',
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
                const SizedBox(height: 12),
                Expanded(
                  child: switch (_phase) {
                    _PassPlayPhase.privacyPeek => _buildPrivacyCurtain(),
                    _PassPlayPhase.mantriGuess => _buildTableGuess(),
                    _PassPlayPhase.roundResolved => _buildTableGuess(),
                    _PassPlayPhase.matchPodium => _buildPodium(),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrivacyCurtain() {
    final activeName = widget.playerNames[_peekSeat];
    final role = _roles[_peekSeat];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _isHoldingPeek
              ? role.color
              : AppColors.neonCyan.withValues(alpha: 0.55),
          width: 2,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'PLAYER ${_peekSeat + 1} OF 4',
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            activeName.toUpperCase(),
            style: AppTypography.display(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.neonCyan,
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: Center(
              child: _isHoldingPeek
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 76,
                          height: 76,
                          child: CustomPaint(
                            painter: RmcsRoleIconPainter(role: role),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          role.label,
                          style: AppTypography.mono(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: role.color,
                          ),
                        ),
                        Text(
                          '${role.subtitle} • ${role.basePoints} pts',
                          style: AppTypography.display(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.visibility_off_rounded,
                          size: 54,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Press & hold below to secretly view your parchi.\nRelease before passing the phone!',
                          textAlign: TextAlign.center,
                          style: AppTypography.display(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          GestureDetector(
            onTapDown: (_) {
              widget.feedback.selection();
              setState(() {
                _isHoldingPeek = true;
                _hasPeekedCurrent = true;
              });
            },
            onTapUp: (_) => setState(() => _isHoldingPeek = false),
            onTapCancel: () => setState(() => _isHoldingPeek = false),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 15),
              decoration: BoxDecoration(
                color: _isHoldingPeek
                    ? role.color.withValues(alpha: 0.2)
                    : AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _isHoldingPeek ? role.color : AppColors.neonCyan,
                  width: 1.6,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isHoldingPeek
                        ? Icons.visibility_rounded
                        : Icons.touch_app_rounded,
                    color: _isHoldingPeek ? role.color : AppColors.neonCyan,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isHoldingPeek
                        ? 'PEEKING... RELEASE TO HIDE'
                        : 'HOLD TO PEEK YOUR PARCHI',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _isHoldingPeek ? role.color : AppColors.neonCyan,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _hasPeekedCurrent ? _advancePeekPlayer : null,
              child: Text(
                _peekSeat < 3
                    ? 'DONE — PASS TO ${widget.playerNames[_peekSeat + 1].toUpperCase()}'
                    : 'ALL PEEKED — REVEAL RAJA & MANTRI',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableGuess() {
    final totals = RmcsEngine.computeTotals(_history);
    final ranks = RmcsEngine.computeRanks(totals);
    final rajaSeat = _roles.indexOf(RmcsRole.raja);
    final mantriSeat = _roles.indexOf(RmcsRole.mantri);
    final isResolved = _phase == _PassPlayPhase.roundResolved;

    final bannerText = isResolved
        ? ((_lastRecord?.mantriCaughtChor ?? false)
            ? '${widget.playerNames[mantriSeat]} caught the CHOR! (+800)'
            : '${widget.playerNames[mantriSeat]} tapped SIPAHI! Chor stole +800!')
        : '${widget.playerNames[rajaSeat]}: "Mera Mantri Kaun?" • ${widget.playerNames[mantriSeat]}, tap a hidden friend!';

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: (isResolved
                    ? ((_lastRecord?.mantriCaughtChor ?? false)
                        ? AppColors.neonMint
                        : AppColors.neonMagenta)
                    : AppColors.neonGold)
                .withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isResolved
                  ? ((_lastRecord?.mantriCaughtChor ?? false)
                      ? AppColors.neonMint
                      : AppColors.neonMagenta)
                  : AppColors.neonGold,
            ),
          ),
          child: Text(
            bannerText,
            textAlign: TextAlign.center,
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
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
              final revealed = isResolved || isRajaOrMantri;
              final canTap = !isResolved && !isRajaOrMantri;

              return RmcsParchiCard(
                playerName: widget.playerNames[seat],
                role: role,
                isRevealed: revealed,
                totalScore: totals[seat],
                roundPoints: _lastRecord?.points[seat],
                selectableTarget: canTap,
                isLeader: ranks[seat] == 1 && totals[seat] > 0,
                badgeText: !isResolved
                    ? (role == RmcsRole.raja
                        ? 'Mera Mantri Kaun?'
                        : 'Main Mantri Hoon!')
                    : null,
                onTap: canTap ? () => _onMantriTapSuspect(seat) : null,
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        if (isResolved)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                widget.feedback.tap();
                if (_isFinalRound) {
                  if (!_adShownForRun) {
                    _adShownForRun = true;
                    unawaited(widget.ads?.showInterstitialAd() ?? Future<void>.value());
                  }
                  setState(() => _phase = _PassPlayPhase.matchPodium);
                } else {
                  _startNewRound();
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor:
                    _isFinalRound ? AppColors.neonGold : AppColors.neonCyan,
                foregroundColor: AppColors.background,
              ),
              icon: Icon(
                _isFinalRound
                    ? Icons.emoji_events_rounded
                    : Icons.arrow_forward_rounded,
              ),
              label: Text(_isFinalRound ? 'VIEW FINAL PODIUM' : 'NEXT ROUND'),
            ),
          ),
      ],
    );
  }

  Widget _buildPodium() {
    final totals = RmcsEngine.computeTotals(_history);
    final ranks = RmcsEngine.computeRanks(totals);
    final order = [0, 1, 2, 3]..sort((a, b) => totals[b].compareTo(totals[a]));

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
                '${widget.playerNames[order.first].toUpperCase()} WINS!',
                style: AppTypography.display(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neonGold,
                ),
              ),
              Text(
                '${totals[order.first]} pts across $_roundNumber rounds',
                style: AppTypography.mono(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.separated(
            itemCount: 4,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final seat = order[idx];
              final rank = ranks[seat];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: rank == 1 ? AppColors.neonGold : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      RmcsEngine.rankLabel(rank),
                      style: AppTypography.mono(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: rank == 1
                            ? AppColors.neonGold
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.playerNames[seat],
                        style: AppTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${totals[seat]} pts',
                      style: AppTypography.mono(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.neonCyan,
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
            onPressed: _restartMatch,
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
