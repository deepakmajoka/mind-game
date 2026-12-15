import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/parchi_models.dart';
import 'parchi_bot_game_screen.dart';
import 'parchi_hotspot_screen.dart';
import 'parchi_pass_play_screen.dart';

/// Lobby for "16 Parchi: Ram-Sita & Raja-Mantri" — Theme & 3-Mode selector.
class ParchiHubScreen extends StatefulWidget {
  const ParchiHubScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<ParchiHubScreen> createState() => _ParchiHubScreenState();
}

class _ParchiHubScreenState extends State<ParchiHubScreen> {
  ParchiTheme _selectedTheme = ParchiTheme.ramayan;

  Future<void> _launch(Widget screen) async {
    await widget.feedback.tap();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('16 PARCHI')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF281B0E), AppColors.surface],
                  ),
                  border: Border.all(
                    color: AppColors.neonGold.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.style_rounded,
                          color: AppColors.neonGold,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Ram-Sita & Raja-Mantri',
                            style: AppTypography.display(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pass 1 parchi clockwise each turn. Collect 4 matching parchis and hit SHOW! (Pakkad) before your rivals!',
                      style: AppTypography.display(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '1. SELECT CARD THEME',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: ParchiTheme.values.map((theme) {
                  final active = theme == _selectedTheme;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: theme == ParchiTheme.ramayan ? 10 : 0,
                      ),
                      child: GestureDetector(
                        onTap: () {
                          widget.feedback.selection();
                          setState(() => _selectedTheme = theme);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.neonGold.withValues(alpha: 0.16)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color:
                                  active ? AppColors.neonGold : AppColors.border,
                              width: active ? 1.8 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                theme.label,
                                style: AppTypography.display(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: active
                                      ? AppColors.neonGold
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                theme.subtitle,
                                style: AppTypography.mono(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              Text(
                '2. CHOOSE GAME MODE',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 10),
              _ModeCard(
                icon: Icons.smart_toy_rounded,
                accent: AppColors.neonGold,
                title: 'Vs 3 Smart Bots',
                subtitle: 'Solo reflex race against 3 smart AI opponents.',
                onTap: () => _launch(
                  ParchiBotGameScreen(
                    storage: widget.storage,
                    feedback: widget.feedback,
                    ads: widget.ads,
                    theme: _selectedTheme,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _ModeCard(
                icon: Icons.groups_rounded,
                accent: AppColors.neonCyan,
                title: 'Pass & Play (1 Phone)',
                subtitle: '4 friends on 1 device with privacy curtain.',
                onTap: () => _launch(
                  ParchiPassPlayScreen(
                    feedback: widget.feedback,
                    ads: widget.ads,
                    theme: _selectedTheme,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _ModeCard(
                icon: Icons.qr_code_2_rounded,
                accent: AppColors.neonMint,
                title: 'Hotspot Multiplayer (QR + Chat)',
                subtitle: '2–4 phones on offline Wi-Fi/Hotspot with live emojis.',
                onTap: () => _launch(
                  ParchiHotspotScreen(
                    feedback: widget.feedback,
                    ads: widget.ads,
                    theme: _selectedTheme,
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

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.45), width: 1.4),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Icon(icon, color: accent, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.display(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppTypography.display(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 16, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}
