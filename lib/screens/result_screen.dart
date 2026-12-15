import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/services/ad_service.dart';
import '../core/services/feedback_service.dart';
import '../core/services/storage_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/brain_age_calculator.dart';
import '../models/game_result.dart';
import '../widgets/shareable_score_card.dart';

/// Post-game summary screen with scorecard sharing, breakdown stats, and banner ad.
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.result,
    required this.brainAge,
    required this.streak,
    required this.ads,
    required this.feedback,
    required this.replayBuilder,
  });

  final GameResult result;
  final int? brainAge;
  final int streak;
  final AdService ads;
  final FeedbackService feedback;
  final WidgetBuilder replayBuilder;

  /// Shared completion pipeline for all 5 games: persists scores, updates streak
  /// & Brain Age, triggers post-game interstitial cadence, and navigates here.
  static Future<void> completeAndNavigate({
    required BuildContext context,
    required StorageService storage,
    required FeedbackService feedback,
    required AdService ads,
    required GameType gameType,
    required double score,
    required Map<String, String> details,
    required WidgetBuilder replayBuilder,
  }) async {
    final isNewBest = await storage.saveScoreIfBest(gameType, score);
    final streak = await storage.recordPlayToday();
    final bestScores = storage.getAllBestScores();
    final report = BrainAgeCalculator.calculate(bestScores);
    await storage.saveBrainAge(report.brainAge);

    if (isNewBest) {
      await feedback.newBest();
    } else {
      await feedback.success();
    }

    await ads.onGameCompleted();

    if (!context.mounted) return;
    final percentile = BrainAgeCalculator.percentileFor(gameType, score);
    final result = GameResult(
      gameType: gameType,
      score: score,
      unit: gameType.unit,
      isNewBest: isNewBest,
      percentile: percentile,
      timestamp: DateTime.now(),
      details: details,
    );

    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(
          result: result,
          brainAge: report.brainAge,
          streak: streak,
          ads: ads,
          feedback: feedback,
          replayBuilder: replayBuilder,
        ),
      ),
    );
  }

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey _shareCardKey = GlobalKey();
  late final AnimationController _entryController;
  late final Animation<double> _fadeAnimation;

  BannerAd? _bannerAd;
  bool _isBannerLoaded = false;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..forward();
    _fadeAnimation = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );

    _bannerAd = widget.ads.createResultBanner(
      onLoaded: () {
        if (mounted) {
          setState(() => _isBannerLoaded = true);
        }
      },
      onFailed: () {
        if (mounted) {
          setState(() {
            _isBannerLoaded = false;
            _bannerAd = null;
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _entryController.dispose();
    _bannerAd?.dispose();
    super.dispose();
  }

  Future<void> _shareScorecard() async {
    if (_isSharing) return;
    await widget.feedback.tap();
    setState(() => _isSharing = true);

    try {
      final renderObject = _shareCardKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('Scorecard boundary unavailable');
      }

      final image = await renderObject.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Failed to encode scorecard image');
      }

      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/mindage_${widget.result.gameType.storageKey}.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List());

      final brainAgeText = widget.brainAge != null
          ? 'My Brain Age is ${widget.brainAge} yrs!'
          : 'Training my neural speed!';

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text:
              'I scored ${widget.result.formattedScore} (${widget.result.topPercentileLabel}) in ${widget.result.gameType.title} on Brain Age & Puzzles! $brainAgeText',
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to export scorecard on this device.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  void _playAgain() {
    widget.feedback.tap();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.replayBuilder),
    );
  }

  void _backToHub() {
    widget.feedback.tap();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(widget.result.gameType);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SESSION COMPLETE'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Back to Hub',
            onPressed: _backToHub,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ShareableScoreCard(
                        boundaryKey: _shareCardKey,
                        result: widget.result,
                        brainAge: widget.brainAge,
                        streak: widget.streak,
                      ),
                      const SizedBox(height: 18),
                      _PercentileMeter(
                        percentile: widget.result.percentile,
                        accent: accent,
                      ),
                      if (widget.result.details.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _BreakdownGrid(details: widget.result.details),
                      ],
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _playAgain,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: AppColors.background,
                        ),
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('PLAY AGAIN'),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isSharing ? null : _shareScorecard,
                              icon: _isSharing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.ios_share_rounded),
                              label: Text(_isSharing ? 'SAVING...' : 'SHARE'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _backToHub,
                              icon: const Icon(Icons.dashboard_rounded),
                              label: const Text('HUB'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_isBannerLoaded && _bannerAd != null)
              Container(
                width: double.infinity,
                color: AppColors.background,
                padding: const EdgeInsets.symmetric(vertical: 4),
                alignment: Alignment.center,
                child: SizedBox(
                  width: _bannerAd!.size.width.toDouble(),
                  height: _bannerAd!.size.height.toDouble(),
                  child: AdWidget(ad: _bannerAd!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PercentileMeter extends StatelessWidget {
  const _PercentileMeter({
    required this.percentile,
    required this.accent,
  });

  final double percentile;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final progress = (percentile / 100.0).clamp(0.02, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'COGNITIVE PERCENTILE',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 0.9,
                ),
              ),
              const Spacer(),
              Text(
                'Faster/higher than ${percentile.round()}%',
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownGrid extends StatelessWidget {
  const _BreakdownGrid({required this.details});

  final Map<String, String> details;

  @override
  Widget build(BuildContext context) {
    final entries = details.entries.toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: entries.map((entry) {
          return SizedBox(
            width: (MediaQuery.sizeOf(context).width - 84) / 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key.toUpperCase(),
                  style: AppTypography.mono(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  entry.value,
                  style: AppTypography.mono(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
