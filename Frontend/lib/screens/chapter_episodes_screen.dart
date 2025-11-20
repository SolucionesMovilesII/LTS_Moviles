import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/episode_provider.dart';
import '../providers/lives_provider.dart';
import '../models/episode.dart';
import '../widgets/app_banner.dart';
import '../widgets/episode_node.dart';
import '../widgets/progress_path.dart';
import '../widgets/episode_progress_indicator.dart';
import '../widgets/repeat_chapter_dialog.dart';
import '../widgets/episode_layout.dart'; // <-- NUEVO helper
import '../l10n/app_localizations.dart';
import 'episode_screen.dart';

class ChapterEpisodesScreen extends StatefulWidget {
  final String chapterTitle;

  const ChapterEpisodesScreen({super.key, required this.chapterTitle});

  @override
  State<ChapterEpisodesScreen> createState() => _ChapterEpisodesScreenState();
}

class _ChapterEpisodesScreenState extends State<ChapterEpisodesScreen>
    with TickerProviderStateMixin {
  late AnimationController _cascadeController;
  List<Animation<double>> _cascadeAnimations = const [];

  @override
  void initState() {
    super.initState();

    _cascadeController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    // Si el provider aún no cargó, lánzalo aquí (por seguridad)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<EpisodeProvider>(context, listen: false);
      if (provider.currentChapter == null) {
        provider.init();
      }
    });
  }

  @override
  void dispose() {
    _cascadeController.dispose();
    super.dispose();
  }

  void _ensureCascadeAnimations(int count) {
    if (_cascadeAnimations.length == count) return;
    _cascadeController.reset();

    _cascadeAnimations = List.generate(count, (index) {
      final start = (index * 0.12).clamp(0.0, 0.7);
      final end = (start + 0.38).clamp(start, 1.0);
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _cascadeController,
          curve: Interval(start, end, curve: Curves.easeOutBack),
        ),
      );
    });

    _cascadeController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<EpisodeProvider>(context);
    final chapter = provider.currentChapter;
    final isLoading = provider.isLoadingChapter;
    final error = provider.errorMessage;

    final bannerTitle = chapter?.title ?? widget.chapterTitle;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      appBar: AppBar(
        toolbarHeight: 0,
        backgroundColor: Theme.of(context).colorScheme.primary,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Theme.of(context).colorScheme.primary,
          statusBarIconBrightness:
              Theme.of(context).brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark,
          statusBarBrightness: Theme.of(context).brightness,
        ),
      ),
      body: Column(
        children: [
          // Banner con vidas reales
          Consumer<LivesProvider>(
            builder: (_, lives, __) => AppBanner(
              title: bannerTitle,
              subtitle: AppLocalizations.of(context)!.chapterProgress,
              livesText: AppLocalizations.of(
                context,
              )!.livesRemaining(lives.currentLives),
            ),
          ),

          Expanded(
            child: Builder(
              builder: (_) {
                if (isLoading && chapter == null) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (error != null && chapter == null) {
                  return _ErrorView(
                    message: error,
                    onRetry: () => provider.loadChapter(),
                  );
                }

                final episodes = chapter?.episodes ?? const <Episode>[];
                if (episodes.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        AppLocalizations.of(context)!.episodeContentPlaceholder,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                _ensureCascadeAnimations(episodes.length);

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final screenSize = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );

                    // ¡ÚNICA fuente de la verdad!
                    final positions = EpisodeLayout.positionsFor(
                      screenSize,
                      episodes.length,
                    );

                    return Stack(
                      children: [
                        // Path de progreso (usa MISMAS posiciones)
                        Positioned.fill(
                          child: ProgressPath(
                            episodes: episodes,
                            screenSize: screenSize,
                            positions: positions, // <-- clave
                          ),
                        ),

                        // Nodos animados en esas posiciones
                        ...episodes.asMap().entries.map((entry) {
                          final index = entry.key;
                          final episode = entry.value;
                          final position = positions[index];

                          final anim = _cascadeAnimations.isNotEmpty
                              ? _cascadeAnimations[index]
                              : kAlwaysCompleteAnimation;

                          return AnimatedBuilder(
                            animation: anim,
                            builder: (context, _) {
                              final v = anim.value.clamp(0.0, 1.0);
                              return Positioned(
                                left: position.dx - 40,
                                top: position.dy - 40,
                                child: Transform.scale(
                                  scale: v,
                                  child: Opacity(
                                    opacity: v,
                                    child: EpisodeNode(
                                      episode: episode,
                                      onTap: () =>
                                          _handleEpisodeTap(provider, episode),
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        }),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          // Indicador inferior
          Consumer<EpisodeProvider>(
            builder: (_, p, __) {
              final eps = p.currentChapter?.episodes ?? const <Episode>[];
              return EpisodeProgressIndicator(episodes: eps);
            },
          ),

          // Repetir capítulo si está completo
          Consumer<EpisodeProvider>(
            builder: (_, p, __) {
              final ch = p.currentChapter;
              if (ch == null) return const SizedBox.shrink();
              final done = ch.completedEpisodes == ch.totalEpisodes;
              if (!done) return const SizedBox.shrink();

              return Container(
                padding: const EdgeInsets.all(16),
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _handleRepeatChapter(p),
                  icon: const Icon(Icons.refresh),
                  label: Text(AppLocalizations.of(context)!.repeatChapter),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.secondaryContainer,
                    foregroundColor: Theme.of(
                      context,
                    ).colorScheme.onSecondaryContainer,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _handleEpisodeTap(EpisodeProvider provider, Episode episode) {
    if (episode.status == EpisodeStatus.locked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.completePreviousEpisode),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    provider.selectEpisode(episode.id);

    final epiProv = context
        .read<EpisodeProvider>(); // misma instancia que arriba
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: epiProv, // 👈 PASA LA MISMA INSTANCIA
          child: EpisodeScreen(episode: episode),
        ),
      ),
    );
  }

  Future<void> _handleRepeatChapter(EpisodeProvider provider) async {
    final chapter = provider.currentChapter!;
    final currentScore = (chapter.overallProgress * 100).round();

    final shouldRepeat = await context.showRepeatChapterDialog(
      chapterTitle: chapter.title,
      currentScore: currentScore,
    );

    if (shouldRepeat == true) {
      await provider.resetChapterForRepetition(chapter.id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.chapterResetForRepetition(chapter.title),
          ),
          duration: const Duration(seconds: 3),
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        ),
      );
    }
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context)!.retry),
            ),
          ],
        ),
      ),
    );
  }
}
