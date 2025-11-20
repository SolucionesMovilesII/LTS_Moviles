import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/episode.dart';
import '../providers/episode_provider.dart';
import '../providers/lives_provider.dart';
import '../widgets/app_banner.dart';
import '../l10n/app_localizations.dart';

class EpisodeScreen extends StatefulWidget {
  final Episode episode; // episodio “semilla” que llega desde la lista

  const EpisodeScreen({super.key, required this.episode});

  @override
  State<EpisodeScreen> createState() => _EpisodeScreenState();
}

class _EpisodeScreenState extends State<EpisodeScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final epiProvider = Provider.of<EpisodeProvider>(context);
    final isLoading = epiProvider.isLoadingChapter;
    final isUpdating = epiProvider.isUpdating;

    // Obtenemos una versión “viva” del episodio desde el provider
    final liveEpisode = context.select<EpisodeProvider, Episode?>(
      (p) => p.getEpisodeById(widget.episode.id),
    );
    final episode = liveEpisode ?? widget.episode;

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
          // Header Banner con vidas reales
          Consumer<LivesProvider>(
            builder: (_, livesProvider, __) {
              final livesText = AppLocalizations.of(
                context,
              )!.livesRemaining(livesProvider.currentLives);
              return AppBanner(
                title: episode.title,
                subtitle: episode.difficulty.name,
                livesText: livesText,
              );
            },
          ),

          // Content
          Expanded(
            child: Stack(
              children: [
                RefreshIndicator(
                  onRefresh: () async {
                    await epiProvider.loadChapter(); // recarga desde API
                  },
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Loader inicial de capítulo
                          if (isLoading) ...[
                            const SizedBox(height: 24),
                            _LoadingCard(
                              message: AppLocalizations.of(context)!.loading,
                            ),
                          ],

                          if (!isLoading) ...[
                            // === INFO GENERAL DEL EPISODIO ===
                            Card(
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 50,
                                          height: 50,
                                          decoration: BoxDecoration(
                                            color: episode.difficulty.color,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            episode.statusIcon,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                episode.title,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleLarge
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                episode.difficulty.name,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      color: episode
                                                          .difficulty
                                                          .color,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),

                                    if (episode.description != null &&
                                        episode.description!.isNotEmpty) ...[
                                      const SizedBox(height: 16),
                                      Text(
                                        episode.description!,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodyLarge,
                                      ),
                                    ],

                                    const SizedBox(height: 16),

                                    // Progress Bar
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              AppLocalizations.of(
                                                context,
                                              )!.progress,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            Text(
                                              '${(episode.progress * 100).round()}%',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                    color: episode
                                                        .difficulty
                                                        .color,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        LinearProgressIndicator(
                                          value: episode.progress,
                                          backgroundColor: Theme.of(
                                            context,
                                          ).colorScheme.surfaceContainerHighest,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                episode.difficulty.color,
                                              ),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 24),

                            // === CONTENIDO REAL DEL EPISODIO (VOCABULARIO) ===
                            Card(
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.episodeContent,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    const SizedBox(height: 16),
                                    _EpisodeContentCard(episode: episode),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 24),

                            // === BOTONES DE ACCIÓN ===
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed:
                                        episode.status !=
                                                EpisodeStatus.locked &&
                                            !isUpdating
                                        ? () => _startEpisode(context, episode)
                                        : null,
                                    icon: Icon(
                                      episode.status == EpisodeStatus.completed
                                          ? Icons.replay
                                          : Icons.play_arrow,
                                    ),
                                    label: Text(
                                      episode.status == EpisodeStatus.completed
                                          ? AppLocalizations.of(
                                              context,
                                            )!.replayEpisode
                                          : AppLocalizations.of(
                                              context,
                                            )!.startEpisode,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      foregroundColor: Theme.of(
                                        context,
                                      ).colorScheme.onPrimary,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHighest,
                                    foregroundColor: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                    padding: const EdgeInsets.all(16),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Icon(Icons.arrow_back),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

                // Overlay mientras se actualiza
                if (isUpdating)
                  Container(
                    color: Colors.black.withOpacity(0.08),
                    child: const Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startEpisode(BuildContext context, Episode episode) async {
    final provider = Provider.of<EpisodeProvider>(context, listen: false);

    // Mensaje de inicio
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context)!.startingEpisode(episode.title),
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      ),
    );

    // Selecciona + crea sesión (si aplica)
    provider.selectEpisode(episode.id);
    await provider.playEpisode(episode.id);

    // Mostramos diálogo con el CONTENIDO REAL del episodio
    if (mounted) {
      _showEpisodeContentDialog(context, episode);
    }
  }

  void _showEpisodeContentDialog(BuildContext context, Episode episode) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        final theme = Theme.of(context);

        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.play_circle_filled, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  episode.title,
                  style: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: _EpisodeContentCard(episode: episode),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                AppLocalizations.of(context)!.cancel,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await _completeEpisode(context, episode);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              child: const Text('Completar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _completeEpisode(BuildContext context, Episode episode) async {
    final provider = Provider.of<EpisodeProvider>(context, listen: false);

    await provider.updateProgress(episode.id, 1.0);
    await provider.completeEpisode(episode.id);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('¡Episodio "${episode.title}" completado! 🎉'),
        duration: const Duration(seconds: 3),
        backgroundColor: Colors.green,
      ),
    );
  }
}

// =================== WIDGETS AUXILIARES ===================

class _LoadingCard extends StatelessWidget {
  final String message;
  const _LoadingCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EpisodeContentCard extends StatelessWidget {
  final Episode episode;
  const _EpisodeContentCard({required this.episode});

  bool get _hasAudio => (episode.raw?['audioUrl'] ?? '').toString().isNotEmpty;
  bool get _hasImage => (episode.raw?['imageUrl'] ?? '').toString().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Título y traducción
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: episode.difficulty.color,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.play_arrow, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        episode.englishTerm,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (episode.spanishTranslation.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          episode.spanishTranslation,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_hasAudio)
                  IconButton(
                    tooltip: 'Reproducir',
                    onPressed: () {
                      // TODO: reproducir audioUrl (episode.raw!['audioUrl'])
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Play audio (TODO)')),
                      );
                    },
                    icon: Icon(
                      Icons.volume_up,
                      color: theme.colorScheme.primary,
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 16),

            // Pronunciación
            if (episode.pronunciation.isNotEmpty) ...[
              Text(
                '/${episode.pronunciation}/',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Definición
            if (episode.definition.isNotEmpty) ...[
              Text(
                'Definición',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(episode.definition, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
            ],

            // Ejemplo
            if (episode.exampleSentence.isNotEmpty ||
                episode.exampleTranslation.isNotEmpty) ...[
              Text(
                'Ejemplo',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (episode.exampleSentence.isNotEmpty)
                      Text(
                        '“${episode.exampleSentence}”',
                        style: theme.textTheme.bodyMedium,
                      ),
                    if (episode.exampleTranslation.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        episode.exampleTranslation,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Imagen (si la hubiera)
            if (_hasImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  episode.raw!['imageUrl'],
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Tags
            if (episode.tags.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: episode.tags
                    .map(
                      (t) => Chip(
                        label: Text('#$t'),
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
