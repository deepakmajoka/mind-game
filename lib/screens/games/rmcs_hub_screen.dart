import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/rmcs_models.dart';
import 'rmcs_bot_screen.dart';
import 'rmcs_hotspot_screen.dart';
import 'rmcs_pass_play_screen.dart';

/// Lobby for "Raja-Mantri-Chor-Sipahi: 1000-800-500-0" with player setup & 3 modes.
class RmcsHubScreen extends StatefulWidget {
  const RmcsHubScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<RmcsHubScreen> createState() => _RmcsHubScreenState();
}

class _RmcsHubScreenState extends State<RmcsHubScreen> {
  static const List<String> _defaultNames = [
    'Deepak',
    'Rahul',
    'Amit',
    'Neha',
  ];

  late final List<TextEditingController> _nameControllers;
  RmcsRoundPreset _roundPreset = RmcsRoundPreset.five;

  @override
  void initState() {
    super.initState();
    _nameControllers = List.generate(
      4,
      (i) => TextEditingController(text: _defaultNames[i]),
    );
  }

  @override
  void dispose() {
    for (final c in _nameControllers) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _resolvedNames() {
    return List.generate(4, (i) {
      final text = _nameControllers[i].text.trim();
      return text.isEmpty ? _defaultNames[i] : text;
    });
  }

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
      appBar: AppBar(title: const Text('RAJA MANTRI CHOR SIPAHI')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF28172B), AppColors.surface],
                  ),
                  border: Border.all(
                    color: AppColors.neonMagenta.withValues(alpha: 0.55),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1000 • 800 • 500 • 0',
                      style: AppTypography.mono(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.neonGold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Raja (1000) asks "Mera Mantri Kaun?". Mantri (800) must catch Chor (0) — wrong guess swaps 800 pts to Chor!',
                      style: AppTypography.display(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '1. CUSTOM PLAYER NAMES',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 4,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.8,
                ),
                itemBuilder: (context, i) {
                  return TextField(
                    controller: _nameControllers[i],
                    maxLength: 12,
                    style: AppTypography.display(fontSize: 13),
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      prefixText: 'P${i + 1}: ',
                      prefixStyle: AppTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.neonCyan,
                      ),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              Text(
                '2. TOTAL ROUNDS',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: RmcsRoundPreset.values.map((preset) {
                  final active = preset == _roundPreset;
                  return ChoiceChip(
                    label: Text(preset.label),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: AppColors.neonGold.withValues(alpha: 0.22),
                    backgroundColor: AppColors.surface,
                    side: BorderSide(
                      color: active ? AppColors.neonGold : AppColors.border,
                    ),
                    labelStyle: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color:
                          active ? AppColors.neonGold : AppColors.textSecondary,
                    ),
                    onSelected: (_) {
                      widget.feedback.selection();
                      setState(() => _roundPreset = preset);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              Text(
                '3. CHOOSE MODE',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 10),
              _RmcsModeCard(
                icon: Icons.smart_toy_rounded,
                accent: AppColors.neonGold,
                title: 'Solo vs 3 Smart AI Bots',
                subtitle: 'Play as P1 against 3 smart bots with live scoreboard.',
                onTap: () => _launch(
                  RmcsBotScreen(
                    storage: widget.storage,
                    feedback: widget.feedback,
                    ads: widget.ads,
                    playerNames: _resolvedNames(),
                    totalRounds: _roundPreset.count,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _RmcsModeCard(
                icon: Icons.groups_rounded,
                accent: AppColors.neonCyan,
                title: 'Pass & Play (1 Phone)',
                subtitle: '4 friends on 1 device with hold-to-peek curtain.',
                onTap: () => _launch(
                  RmcsPassPlayScreen(
                    feedback: widget.feedback,
                    ads: widget.ads,
                    playerNames: _resolvedNames(),
                    totalRounds: _roundPreset.count,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _RmcsModeCard(
                icon: Icons.qr_code_2_rounded,
                accent: AppColors.neonMint,
                title: 'Hotspot Multiplayer (QR + Chat)',
                subtitle: '4 phones on offline Wi-Fi/Hotspot with synced ledger.',
                onTap: () => _launch(
                  RmcsHotspotScreen(
                    feedback: widget.feedback,
                    ads: widget.ads,
                    totalRounds: _roundPreset.count,
                    defaultName: _resolvedNames().first,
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

class _RmcsModeCard extends StatelessWidget {
  const _RmcsModeCard({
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
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.display(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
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
              Icon(Icons.arrow_forward_ios_rounded, size: 15, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}
