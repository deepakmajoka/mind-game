import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/rmcs_models.dart';

/// Pure-Dart CustomPainter drawing Crown (Raja), Scroll (Mantri), Shield (Sipahi), or Mask (Chor).
class RmcsRoleIconPainter extends CustomPainter {
  const RmcsRoleIconPainter({required this.role});

  final RmcsRole role;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.4;
    final stroke = Paint()
      ..color = role.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = role.color.withValues(alpha: 0.2)
      ..style = PaintingStyle.fill;

    switch (role) {
      case RmcsRole.raja:
        // Royal Crown
        final path = Path()
          ..moveTo(c.dx - r * 0.85, c.dy + r * 0.55)
          ..lineTo(c.dx - r * 0.95, c.dy - r * 0.35)
          ..lineTo(c.dx - r * 0.4, c.dy + r * 0.05)
          ..lineTo(c.dx, c.dy - r * 0.7)
          ..lineTo(c.dx + r * 0.4, c.dy + r * 0.05)
          ..lineTo(c.dx + r * 0.95, c.dy - r * 0.35)
          ..lineTo(c.dx + r * 0.85, c.dy + r * 0.55)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
        canvas.drawCircle(c + Offset(0, -r * 0.78), 2.5, Paint()..color = role.color);
      case RmcsRole.mantri:
        // Minister's Royal Scroll
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: r * 1.4, height: r * 1.5),
          const Radius.circular(5),
        );
        canvas.drawRRect(rect, fill);
        canvas.drawRRect(rect, stroke);
        canvas.drawLine(
          Offset(c.dx - r * 0.4, c.dy - r * 0.28),
          Offset(c.dx + r * 0.4, c.dy - r * 0.28),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx - r * 0.4, c.dy + r * 0.05),
          Offset(c.dx + r * 0.4, c.dy + r * 0.05),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx - r * 0.4, c.dy + r * 0.38),
          Offset(c.dx + r * 0.15, c.dy + r * 0.38),
          stroke,
        );
      case RmcsRole.sipahi:
        // Soldier's Shield
        final shield = Path()
          ..moveTo(c.dx, c.dy - r * 0.85)
          ..lineTo(c.dx + r * 0.78, c.dy - r * 0.48)
          ..lineTo(c.dx + r * 0.65, c.dy + r * 0.25)
          ..lineTo(c.dx, c.dy + r * 0.9)
          ..lineTo(c.dx - r * 0.65, c.dy + r * 0.25)
          ..lineTo(c.dx - r * 0.78, c.dy - r * 0.48)
          ..close();
        canvas.drawPath(shield, fill);
        canvas.drawPath(shield, stroke);
        canvas.drawLine(
          Offset(c.dx, c.dy - r * 0.45),
          Offset(c.dx, c.dy + r * 0.45),
          stroke,
        );
      case RmcsRole.chor:
        // Thief's Domino Mask
        final mask = Path()
          ..moveTo(c.dx - r * 0.9, c.dy - r * 0.2)
          ..quadraticBezierTo(c.dx, c.dy - r * 0.55, c.dx + r * 0.9, c.dy - r * 0.2)
          ..lineTo(c.dx + r * 0.82, c.dy + r * 0.32)
          ..quadraticBezierTo(c.dx + r * 0.35, c.dy + r * 0.45, c.dx, c.dy + r * 0.15)
          ..quadraticBezierTo(c.dx - r * 0.35, c.dy + r * 0.45, c.dx - r * 0.82, c.dy + r * 0.32)
          ..close();
        canvas.drawPath(mask, fill);
        canvas.drawPath(mask, stroke);
        canvas.drawCircle(Offset(c.dx - r * 0.36, c.dy + r * 0.02), r * 0.17, Paint()..color = AppColors.background);
        canvas.drawCircle(Offset(c.dx + r * 0.36, c.dy + r * 0.02), r * 0.17, Paint()..color = AppColors.background);
    }
  }

  @override
  bool shouldRepaint(covariant RmcsRoleIconPainter oldDelegate) =>
      oldDelegate.role != role;
}

/// Folded or revealed paper Parchi card for one of the 4 players.
class RmcsParchiCard extends StatelessWidget {
  const RmcsParchiCard({
    super.key,
    required this.playerName,
    required this.role,
    required this.isRevealed,
    required this.totalScore,
    this.roundPoints,
    this.selectableTarget = false,
    this.isLeader = false,
    this.isBot = false,
    this.badgeText,
    this.onTap,
  });

  final String playerName;
  final RmcsRole role;
  final bool isRevealed;
  final int totalScore;
  final int? roundPoints;
  final bool selectableTarget;
  final bool isLeader;
  final bool isBot;
  final String? badgeText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selectableTarget
        ? AppColors.neonMagenta
        : isRevealed
            ? role.color
            : AppColors.border;

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: borderColor,
          width: selectableTarget || isRevealed ? 1.8 : 1.1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                children: [
                  if (isLeader)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.workspace_premium_rounded,
                        size: 14,
                        color: AppColors.neonGold,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      playerName,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.display(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '$totalScore',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.neonGold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: isRevealed
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: CustomPaint(
                              painter: RmcsRoleIconPainter(role: role),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            role.label,
                            style: AppTypography.mono(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: role.color,
                            ),
                          ),
                          if (roundPoints != null)
                            Text(
                              '+$roundPoints pts',
                              style: AppTypography.mono(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: roundPoints! > 0
                                    ? AppColors.neonMint
                                    : AppColors.textMuted,
                              ),
                            )
                          else if (badgeText != null)
                            Text(
                              badgeText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.mono(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: role.color,
                              ),
                            ),
                        ],
                      )
                    : Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: selectableTarget
                              ? AppColors.neonMagenta.withValues(alpha: 0.12)
                              : AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selectableTarget
                                ? AppColors.neonMagenta.withValues(alpha: 0.6)
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              selectableTarget
                                  ? Icons.gps_fixed_rounded
                                  : isBot
                                      ? Icons.mail_lock_rounded
                                      : Icons.lock_rounded,
                              size: 26,
                              color: selectableTarget
                                  ? AppColors.neonMagenta
                                  : AppColors.textMuted,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              selectableTarget ? 'TAP SUSPECT' : 'FOLDED PARCHI',
                              style: AppTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: selectableTarget
                                    ? AppColors.neonMagenta
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact always-visible cumulative scoreboard strip with expandable full ledger trigger.
class RmcsCompactScoreBar extends StatelessWidget {
  const RmcsCompactScoreBar({
    super.key,
    required this.playerNames,
    required this.history,
    required this.roundLabel,
  });

  final List<String> playerNames;
  final List<RmcsRoundRecord> history;
  final String roundLabel;

  void _openLedger(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RmcsScoreboardSheet(
        playerNames: playerNames,
        history: history,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totals = RmcsEngine.computeTotals(history);
    final ranks = RmcsEngine.computeRanks(totals);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                roundLabel,
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neonCyan,
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _openLedger(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.neonGold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.neonGold.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.table_chart_rounded,
                        size: 13,
                        color: AppColors.neonGold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'SCOREBOARD',
                        style: AppTypography.mono(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neonGold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(4, (i) {
              final isLeader = ranks[i] == 1 && totals[i] > 0;
              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
                  padding: const EdgeInsets.symmetric(
                    vertical: 5,
                    horizontal: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isLeader
                          ? AppColors.neonGold.withValues(alpha: 0.6)
                          : AppColors.border,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isLeader)
                            const Padding(
                              padding: EdgeInsets.only(right: 2),
                              child: Icon(
                                Icons.workspace_premium_rounded,
                                size: 11,
                                color: AppColors.neonGold,
                              ),
                            ),
                          Flexible(
                            child: Text(
                              playerNames[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.display(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${totals[i]}',
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isLeader
                              ? AppColors.neonGold
                              : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Expandable full round-by-round 4-player Scoreboard Ledger Sheet.
class RmcsScoreboardSheet extends StatelessWidget {
  const RmcsScoreboardSheet({
    super.key,
    required this.playerNames,
    required this.history,
  });

  final List<String> playerNames;
  final List<RmcsRoundRecord> history;

  @override
  Widget build(BuildContext context) {
    final totals = RmcsEngine.computeTotals(history);
    final ranks = RmcsEngine.computeRanks(totals);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.65,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.leaderboard_rounded,
                    color: AppColors.neonGold,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'LIVE SCOREBOARD LEDGER',
                    style: AppTypography.display(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Header Row
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      child: Text(
                        'RND',
                        style: AppTypography.mono(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    for (var i = 0; i < 4; i++)
                      Expanded(
                        child: Text(
                          playerNames[i],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: ranks[i] == 1 && totals[i] > 0
                                ? AppColors.neonGold
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: history.isEmpty
                    ? Center(
                        child: Text(
                          'Complete Round 1 to populate the scoreboard.',
                          style: AppTypography.display(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: history.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          color: AppColors.border,
                        ),
                        itemBuilder: (context, idx) {
                          final round = history[idx];
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 7,
                              horizontal: 6,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 34,
                                  child: Text(
                                    'R${round.roundNumber}',
                                    style: AppTypography.mono(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                for (var i = 0; i < 4; i++)
                                  Expanded(
                                    child: Column(
                                      children: [
                                        Text(
                                          '${round.points[i]}',
                                          style: AppTypography.mono(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: round.points[i] > 0
                                                ? round.roles[i].color
                                                : AppColors.textMuted,
                                          ),
                                        ),
                                        Text(
                                          round.roles[i].label[0],
                                          style: AppTypography.mono(
                                            fontSize: 9,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 8),
              // Total & Rank Row
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(
                  color: AppColors.neonGold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.neonGold.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      child: Text(
                        'TOT',
                        style: AppTypography.mono(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.neonGold,
                        ),
                      ),
                    ),
                    for (var i = 0; i < 4; i++)
                      Expanded(
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (ranks[i] == 1 && totals[i] > 0)
                                  const Icon(
                                    Icons.workspace_premium_rounded,
                                    size: 12,
                                    color: AppColors.neonGold,
                                  ),
                                Text(
                                  '${totals[i]}',
                                  style: AppTypography.mono(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: ranks[i] == 1 && totals[i] > 0
                                        ? AppColors.neonGold
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              RmcsEngine.rankLabel(ranks[i]),
                              style: AppTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: ranks[i] == 1
                                    ? AppColors.neonGold
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
