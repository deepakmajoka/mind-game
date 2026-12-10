import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/parchi_models.dart';

/// Unfolded "Parchi" paper chit card supporting tap and swipe-up gestures.
class ParchiCardView extends StatelessWidget {
  const ParchiCardView({
    super.key,
    required this.card,
    required this.enabled,
    required this.onPass,
    this.compact = false,
  });

  final ParchiCard card;
  final bool enabled;
  final VoidCallback onPass;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final accent = ParchiCard.colorFor(card.character);
    final icon = ParchiCard.iconFor(card.character);

    return GestureDetector(
      onTap: enabled ? onPass : null,
      onVerticalDragEnd: enabled
          ? (details) {
              if ((details.primaryVelocity ?? 0) < -120) {
                onPass();
              }
            }
          : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: enabled ? 1.0 : 0.65,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF172035),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: enabled ? accent : accent.withValues(alpha: 0.45),
              width: enabled ? 1.8 : 1.2,
            ),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                // Paper fold crease corner painted in top-right
                Positioned(
                  top: 0,
                  right: 0,
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CustomPaint(
                      painter: _FoldCornerPainter(color: accent),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 6 : 8,
                    vertical: compact ? 8 : 12,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: compact ? 34 : 42,
                        height: compact ? 34 : 42,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Icon(
                          icon,
                          color: accent,
                          size: compact ? 19 : 23,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          card.character,
                          style: AppTypography.mono(
                            fontSize: compact ? 11 : 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      if (enabled && !compact) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.arrow_upward_rounded,
                              size: 11,
                              color: accent.withValues(alpha: 0.85),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              'PASS',
                              style: AppTypography.mono(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: accent.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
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

class _FoldCornerPainter extends CustomPainter {
  const _FoldCornerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = color.withValues(alpha: 0.28),
    );
    canvas.drawLine(
      Offset.zero,
      Offset(size.width, size.height),
      Paint()
        ..color = color.withValues(alpha: 0.65)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _FoldCornerPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Compact seat badge showing an opponent's name, active turn glow, folded parchis,
/// and optional floating emoji/chat bubble.
class ParchiOpponentSeat extends StatelessWidget {
  const ParchiOpponentSeat({
    super.key,
    required this.name,
    required this.cardCount,
    required this.isTurn,
    required this.isBot,
    this.accentColor = AppColors.neonCyan,
    this.bubble,
  });

  final String name;
  final int cardCount;
  final bool isTurn;
  final bool isBot;
  final Color accentColor;
  final ParchiChatBubble? bubble;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isTurn
                ? accentColor.withValues(alpha: 0.14)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isTurn ? accentColor : AppColors.border,
              width: isTurn ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isBot ? Icons.smart_toy_rounded : Icons.person_rounded,
                    size: 14,
                    color: isTurn ? accentColor : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      name,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isTurn ? accentColor : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(cardCount.clamp(0, 5), (i) {
                  return Container(
                    width: 14,
                    height: 20,
                    margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: isTurn
                            ? accentColor.withValues(alpha: 0.65)
                            : AppColors.border,
                      ),
                    ),
                    child: CustomPaint(
                      painter: _FoldedCreasePainter(
                        color: isTurn ? accentColor : AppColors.textMuted,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        if (bubble != null)
          Positioned(
            top: -34,
            child: _FloatingSpeechBubble(bubble: bubble!),
          ),
      ],
    );
  }
}

class _FoldedCreasePainter extends CustomPainter {
  const _FoldedCreasePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(2, size.height * 0.45),
      Offset(size.width - 2, size.height * 0.45),
      p,
    );
    canvas.drawLine(
      Offset(size.width * 0.5, 3),
      Offset(size.width * 0.5, size.height - 3),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _FoldedCreasePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FloatingSpeechBubble extends StatelessWidget {
  const _FloatingSpeechBubble({required this.bubble});

  final ParchiChatBubble bubble;

  @override
  Widget build(BuildContext context) {
    final content = bubble.text.isEmpty
        ? bubble.emoji
        : '${bubble.emoji} ${bubble.text}';
    return Container(
      constraints: const BoxConstraints(maxWidth: 165),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.neonGold, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: AppColors.neonGold.withValues(alpha: 0.25),
            blurRadius: 10,
          ),
        ],
      ),
      child: Text(
        content,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.display(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

/// Glowing "SHOW! (PAKKAD)" CTA button supporting false-show cooldown state.
class ParchiShowButton extends StatelessWidget {
  const ParchiShowButton({
    super.key,
    required this.canWin,
    required this.cooldownSeconds,
    required this.onPressed,
  });

  final bool canWin;
  final int cooldownSeconds;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final onCooldown = cooldownSeconds > 0;
    final bgColor = onCooldown
        ? AppColors.surfaceElevated
        : canWin
            ? AppColors.neonGold
            : AppColors.surface;
    final borderColor = onCooldown
        ? AppColors.neonMagenta
        : canWin
            ? AppColors.neonGold
            : AppColors.border;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: canWin && !onCooldown
            ? [
                BoxShadow(
                  color: AppColors.neonGold.withValues(alpha: 0.45),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onCooldown ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: bgColor,
            foregroundColor: canWin ? AppColors.background : AppColors.textPrimary,
            side: BorderSide(color: borderColor, width: 1.6),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: Icon(
            onCooldown
                ? Icons.timer_rounded
                : canWin
                    ? Icons.celebration_rounded
                    : Icons.pan_tool_rounded,
          ),
          label: Text(
            onCooldown
                ? 'FALSE SHOW COOLDOWN (${cooldownSeconds}s)'
                : canWin
                    ? 'SHOW! (PAKKAD) — CLAIM WIN!'
                    : 'SHOW! (PAKKAD)',
          ),
        ),
      ),
    );
  }
}
