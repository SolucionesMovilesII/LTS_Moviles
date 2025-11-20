import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chapter.dart';
import '../models/episode.dart';
import '../l10n/app_localizations.dart';

import '../utils/api_service.dart';
import '../utils/environment_config.dart';

// Opcional: usa tu servicio de práctica de vocabulario
import '../services/vocabulary_practice_service.dart';

class EpisodeProvider with ChangeNotifier {
  final ApiService _api = ApiService();
  final VocabularyPracticeService _vocabPractice = VocabularyPracticeService();

  // Antes: required this.chapterId (int)
  // Ahora: usamos UUID real del capítulo
  EpisodeProvider({required this.chapterUuid});

  /// UUID real del capítulo (para llamar al backend)
  final String chapterUuid;

  /// Número/índice visible del capítulo (opcional, para UI si lo tienes)
  int? chapterNumber;

  /// Capítulo actual (se carga desde backend)
  Chapter? _currentChapter;
  int? _selectedEpisodeId;

  bool _loadingChapter = false;
  bool _updating = false;
  String? _errorMessage;

  /// Mapeo episodio -> sessionId (si creas sesión de práctica por episodio)
  final Map<int, String> _sessionByEpisode = {};

  // ===== Public Getters =====
  Chapter? get currentChapter => _currentChapter;
  int? get selectedEpisodeId => _selectedEpisodeId;
  bool get isLoadingChapter => _loadingChapter;
  bool get isUpdating => _updating;
  String? get errorMessage => _errorMessage;

  // ===== Init / Load =====
  Future<void> init() async {
    await loadChapter(); // usa chapterUuid interno
  }

  Future<void> loadChapter() async {
    _loadingChapter = true;
    _errorMessage = null;
    notifyListeners();

    Map<String, dynamic>? chapterRaw;

    try {
      final token = await _getAuthToken();
      if (token == null || token.isEmpty) {
        throw Exception('Usuario no autenticado');
      }

      // 1) Obtener lista de capítulos (para título/categoría/number si aplica)
      final chaptersRes = await _api.get(
        '${EnvironmentConfig.fullApiUrl}/vocab/chapters',
        token: token,
      );

      String chapterTitle = 'Chapter';
      String category = 'Vocabulary';

      if (chaptersRes.success) {
        final data = chaptersRes.data;
        // algunos endpoints devuelven { success, data: { chapters: [...] } }
        final payload = (data is Map && data['data'] is Map)
            ? data['data'] as Map
            : data;

        List list;
        if (payload is Map && payload['chapters'] is List) {
          list = payload['chapters'] as List;
        } else if (payload is List) {
          list = payload;
        } else {
          list = const [];
        }

        final List<Map<String, dynamic>> mappedList = list
            .whereType<Map>()
            .map((e) => e.map((key, value) => MapEntry(key.toString(), value)))
            .toList();

        // buscamos por UUID (string), no por entero
        final Map<String, dynamic> found = mappedList.firstWhere(
          (c) => (c['id']?.toString() ?? '') == chapterUuid,
          orElse: () => <String, dynamic>{},
        );

        chapterRaw = found.isNotEmpty ? found : null;

        if (chapterRaw != null) {
          chapterTitle = (chapterRaw['title'] ?? chapterTitle).toString();
          category = (chapterRaw['category'] ?? category).toString();
          // si tu backend manda un "number"/"index", guárdalo para UI
          chapterNumber = int.tryParse((chapterRaw['number'] ?? '').toString());
        }
      }

      // 2) Obtener vocabulario/episodios del capítulo (UUID en la URL)
      final vocabRes = await _api.get(
        '${EnvironmentConfig.fullApiUrl}/vocab/chapters/$chapterUuid/vocabulary',
        token: token,
      );

      List<Episode> episodes = [];
      if (vocabRes.success) {
        final data = vocabRes.data;
        // { success, data: { items: [...] } } ó { items: [...] }
        final payload = (data is Map && data['data'] is Map)
            ? data['data'] as Map
            : data;

        final items = (payload is Map)
            ? (payload['items'] ?? payload['vocabulary'] ?? [])
            : (payload is List ? payload : []);

        episodes = (items as List)
            .whereType<Map>()
            .toList()
            .asMap()
            .entries
            .map(
              (e) => Episode.fromVocabItem(
                Map<String, dynamic>.from(e.value),
                localId: e.key, // 0..N-1
              ),
            )
            .toList();
      }

      // Normalizar estados para evitar que todo quede bloqueado
      episodes = _normalizeEpisodeStatuses(episodes);

      // 3) Calcular overallProgress (promedio de progress)
      double overall = 0.0;
      if (episodes.isNotEmpty &&
          !episodes.any((e) => e.status == EpisodeStatus.current) &&
          !episodes.any((e) => e.status == EpisodeStatus.completed)) {
        episodes[0] = episodes[0].copyWith(status: EpisodeStatus.current);
      }

      // Tu modelo Chapter usa int id. Como el id real es UUID, aquí
      // ponemos un número “visual” (chapterNumber si existe, o 0).
      _currentChapter = Chapter(
        id: chapterNumber ?? 0,
        title: chapterTitle,
        category: category,
        episodes: episodes,
        overallProgress: overall.clamp(0.0, 1.0),
      );
    } catch (e) {
      _errorMessage = 'Error al cargar capítulo: $e';
      if (kDebugMode) print(_errorMessage);

      _currentChapter = Chapter(
        id: chapterNumber ?? 0,
        title: 'Chapter',
        category: 'Vocabulary',
        episodes: const [],
        overallProgress: 0.0,
      );
    } finally {
      _loadingChapter = false;
      notifyListeners();
    }
  }

  // === Normalizador de estados ===
  // Si todo viene "locked", pone:
  // - completed hasta el último con progress=1
  // - current el siguiente (o el primero si ninguno completado)
  List<Episode> _normalizeEpisodeStatuses(List<Episode> eps) {
    if (eps.isEmpty) return eps;

    final hasPlayable = eps.any(
      (e) =>
          e.status == EpisodeStatus.current ||
          e.status == EpisodeStatus.completed,
    );
    if (hasPlayable) return eps;

    int lastCompleted = -1;
    for (int i = 0; i < eps.length; i++) {
      if (eps[i].progress >= 1.0) lastCompleted = i;
    }
    final currentIdx = (lastCompleted + 1).clamp(0, eps.length - 1);

    final List<Episode> fixed = [];
    for (int i = 0; i < eps.length; i++) {
      final e = eps[i];
      if (i < currentIdx) {
        fixed.add(e.copyWith(status: EpisodeStatus.completed));
      } else if (i == currentIdx) {
        fixed.add(e.copyWith(status: EpisodeStatus.current));
      } else {
        fixed.add(e.copyWith(status: EpisodeStatus.locked));
      }
    }
    return fixed;
  }

  // ===== Episode helpers =====
  Episode? getEpisodeById(int id) {
    if (_currentChapter == null) return null;
    try {
      return _currentChapter!.episodes.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  bool canPlayEpisode(int episodeId) {
    final e = getEpisodeById(episodeId);
    if (e == null) return false;
    return e.status == EpisodeStatus.completed ||
        e.status == EpisodeStatus.current;
  }

  void selectEpisode(int episodeId) {
    if (canPlayEpisode(episodeId)) {
      _selectedEpisodeId = episodeId;
      notifyListeners();
    }
  }

  /// Crea sesión de práctica para el episodio (opcional) y "empieza" a jugar
  Future<void> playEpisode(int episodeId) async {
    if (!canPlayEpisode(episodeId)) return;

    final token = await _getAuthToken();
    if (token == null || token.isEmpty) return;

    // 🔒 Si tu API de prácticas no está lista, sal temprano:
    const bool enablePracticeApi = true; // <- apágalo por ahora
    if (!enablePracticeApi) return;

    final userId = await _getUserId();
    if (userId == null || userId.isEmpty) return;

    // Evita recrear sesiones
    if (_sessionByEpisode[episodeId] == null) {
      try {
        final session = await _vocabPractice.createVocabularySession(
          token: token,
          userId: userId,
          chapterId: chapterUuid, // UUID real del capítulo
          episodeId: episodeId.toString(), // id INT del episodio local
        );
        if (session != null) {
          _sessionByEpisode[episodeId] = session.id;
        }
      } catch (e) {
        if (kDebugMode) {
          print('⚠️ createVocabularySession falló (lo ignoro): $e');
        }
      }
    }
  }

  String getTooltipMessage(BuildContext context, Episode episode) {
    switch (episode.status) {
      case EpisodeStatus.completed:
        return AppLocalizations.of(context)!.episodeCompleted;
      case EpisodeStatus.current:
        return AppLocalizations.of(context)!.continueEpisode;
      case EpisodeStatus.locked:
        return AppLocalizations.of(context)!.completePreviousEpisode;
    }
  }

  // ===== Progress / Complete =====
  Future<void> updateProgress(int episodeId, double newProgress) async {
    if (_currentChapter == null) return;

    _updating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final token = await _getAuthToken();
      if (token == null || token.isEmpty) {
        throw Exception('Usuario no autenticado');
      }

      // 👇👇 IMPORTANTE: body SOLO con los campos que el backend acepta
      final res = await _api.post(
        '${EnvironmentConfig.fullApiUrl}/progress',
        token: token,
        withCredentials: true, // mantén esto si CSRF sigue activo
        body: {
          'chapterId': chapterUuid,
          // si tu DTO tiene algo como "module": "vocab", agrégalo aquí
        },
      );

      if (!res.success) {
        throw Exception(res.message);
      }

      // 🔹 A partir de aquí es solo estado local en el cliente, igual que antes
      final idx = _currentChapter!.episodes.indexWhere(
        (e) => e.id == episodeId,
      );
      if (idx != -1) {
        final old = _currentChapter!.episodes[idx];
        final updated = old.copyWith(
          progress: newProgress,
          status: newProgress >= 1.0 ? EpisodeStatus.completed : old.status,
        );

        final newList = [..._currentChapter!.episodes];
        newList[idx] = updated;

        final newOverall = newList.isEmpty
            ? 0.0
            : newList.fold<double>(0.0, (a, e) => a + e.progress) /
                  newList.length;

        _currentChapter = _currentChapter!.copyWith(
          episodes: newList,
          overallProgress: newOverall.clamp(0.0, 1.0),
        );
      }

      // 🔹 Actualiza sesión de práctica si existe
      final sid = _sessionByEpisode[episodeId];
      if (sid != null) {
        await _vocabPractice.updateVocabularySession(
          sessionId: sid,
          token: token,
          progress: (newProgress * 100).round(),
          status: newProgress >= 1.0 ? 'completed' : 'in_progress',
        );
        if (newProgress >= 1.0) {
          await _vocabPractice.completeVocabularySession(
            sessionId: sid,
            token: token,
          );
        }
      }

      _unlockNextIfNeeded(episodeId);
    } catch (e) {
      _errorMessage = 'Error actualizando progreso: $e';
      if (kDebugMode) print(_errorMessage);
    } finally {
      _updating = false;
      notifyListeners();
    }
  }

  Future<void> completeEpisode(int episodeId) async {
    await updateProgress(episodeId, 1.0);
  }

  // ===== Reset para repetición (local) =====
  Future<void> resetChapterForRepetition(int chapterIdParam) async {
    // Como el id “visual” puede no coincidir, sólo resetea si hay capítulo cargado
    if (_currentChapter == null) return;

    final newEpisodes = <Episode>[];
    for (int i = 0; i < _currentChapter!.episodes.length; i++) {
      final ep = _currentChapter!.episodes[i];
      newEpisodes.add(
        ep.copyWith(
          status: i == 0 ? EpisodeStatus.current : EpisodeStatus.locked,
          progress: 0.0,
        ),
      );
    }

    _currentChapter = _currentChapter!.copyWith(
      episodes: newEpisodes,
      overallProgress: 0.0,
    );
    _selectedEpisodeId = null;
    notifyListeners();
  }

  // ===== Helpers internos =====
  void _unlockNextIfNeeded(int episodeId) {
    if (_currentChapter == null) return;

    final eps = _currentChapter!.episodes;
    final idx = eps.indexWhere((e) => e.id == episodeId);
    if (idx == -1) return;

    final curr = eps[idx];
    if (curr.status == EpisodeStatus.completed && idx + 1 < eps.length) {
      final next = eps[idx + 1];
      if (next.status == EpisodeStatus.locked) {
        final newList = [...eps];
        newList[idx + 1] = next.copyWith(status: EpisodeStatus.current);

        final newOverall = newList.isEmpty
            ? 0.0
            : newList.fold<double>(0.0, (a, e) => a + e.progress) /
                  newList.length;

        _currentChapter = _currentChapter!.copyWith(
          episodes: newList,
          overallProgress: newOverall.clamp(0.0, 1.0),
        );
        notifyListeners();
      }
    }
  }

  Future<String?> _getAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  Future<String?> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('auth_user'); // por ejemplo
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw);
      return map['id']?.toString();
    } catch (_) {
      return null;
    }
  }
}

// === Extensión para Chapter con category y overallProgress ===
extension ChapterCopy on Chapter {
  Chapter copyWith({
    int? id,
    String? title,
    String? category,
    List<Episode>? episodes,
    double? overallProgress,
  }) {
    return Chapter(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      episodes: episodes ?? this.episodes,
      overallProgress: overallProgress ?? this.overallProgress,
    );
  }
}
