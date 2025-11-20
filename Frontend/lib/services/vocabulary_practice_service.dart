import 'base_practice_service.dart';
import '../utils/environment_config.dart';
import '../utils/api_service.dart';

/// =====================
/// Data models (tuyos)
/// =====================
class VocabularyPracticeSession {
  final String id;
  final String userId;
  final String? chapterId;
  final String? episodeId;
  final int progress;
  final double score;
  final double maxScore;
  final String status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Campos específicos de vocabulario (no los devuelve repetitions -> default)
  final int wordsStudied;
  final int wordsLearned;
  final int correctAnswers;
  final int incorrectAnswers;
  final String difficultyLevel;
  final List<StudiedWord> studiedWords;

  VocabularyPracticeSession({
    required this.id,
    required this.userId,
    this.chapterId,
    this.episodeId,
    required this.progress,
    required this.score,
    required this.maxScore,
    required this.status,
    required this.startedAt,
    this.endedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.wordsStudied,
    required this.wordsLearned,
    required this.correctAnswers,
    required this.incorrectAnswers,
    required this.difficultyLevel,
    required this.studiedWords,
  });

  /// Mapea de /progress/repetitions (result puede venir en data o raíz)
  factory VocabularyPracticeSession.fromRepetitionJson(
    Map<String, dynamic> raw,
  ) {
    final Map<String, dynamic> json = (raw['data'] is Map) ? raw['data'] : raw;

    final createdAtStr = json['createdAt']?.toString();
    final updatedAtStr = json['updatedAt']?.toString();
    final startedAtStr = json['startedAt']?.toString() ?? createdAtStr;
    final endedAtStr =
        json['completedAt']?.toString() ?? json['endedAt']?.toString();

    return VocabularyPracticeSession(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      chapterId: json['chapterId']?.toString(),
      episodeId: json['episodeId']?.toString(),
      progress: (json['progress'] is num)
          ? (json['progress'] as num).toInt()
          : 0, // 0..100
      score: (json['score'] is num) ? (json['score'] as num).toDouble() : 0.0,
      maxScore: (json['maxScore'] is num)
          ? (json['maxScore'] as num).toDouble()
          : 100.0,
      status: json['status']?.toString() ?? 'in_progress',
      startedAt: DateTime.tryParse(startedAtStr ?? '') ?? DateTime.now(),
      endedAt: endedAtStr != null ? DateTime.tryParse(endedAtStr) : null,
      createdAt: DateTime.tryParse(createdAtStr ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(updatedAtStr ?? '') ?? DateTime.now(),

      // Estos no vienen en repetitions -> defaults seguros
      wordsStudied: json['wordsStudied'] is num ? json['wordsStudied'] : 0,
      wordsLearned: json['wordsLearned'] is num ? json['wordsLearned'] : 0,
      correctAnswers: json['correctAnswers'] is num
          ? json['correctAnswers']
          : 0,
      incorrectAnswers: json['incorrectAnswers'] is num
          ? json['incorrectAnswers']
          : 0,
      difficultyLevel: json['difficultyLevel']?.toString() ?? 'beginner',
      studiedWords: const [],
    );
  }
}

class StudiedWord {
  final String word;
  final String meaning;
  final bool isLearned;
  final int attempts;
  final DateTime studiedAt;

  StudiedWord({
    required this.word,
    required this.meaning,
    required this.isLearned,
    required this.attempts,
    required this.studiedAt,
  });

  factory StudiedWord.fromJson(Map<String, dynamic> json) {
    return StudiedWord(
      word: json['word'] ?? '',
      meaning: json['meaning'] ?? '',
      isLearned: json['isLearned'] ?? false,
      attempts: json['attempts'] ?? 0,
      studiedAt: DateTime.tryParse(json['studiedAt'] ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'word': word,
    'meaning': meaning,
    'isLearned': isLearned,
    'attempts': attempts,
    'studiedAt': studiedAt.toIso8601String(),
  };
}

class VocabularyStats {
  final int totalSessions;
  final int completedSessions;
  final double averageScore;
  final int totalWordsStudied;
  final int totalWordsLearned;
  final double learningRate;
  final DateTime? lastSessionDate;

  VocabularyStats({
    required this.totalSessions,
    required this.completedSessions,
    required this.averageScore,
    required this.totalWordsStudied,
    required this.totalWordsLearned,
    required this.learningRate,
    this.lastSessionDate,
  });

  factory VocabularyStats.fromJson(Map<String, dynamic> raw) {
    final json = (raw['data'] is Map) ? raw['data'] : raw;
    return VocabularyStats(
      totalSessions: json['totalSessions'] ?? json['count'] ?? 0,
      completedSessions: json['completedSessions'] ?? json['completed'] ?? 0,
      averageScore: (json['averageScore'] ?? 0).toDouble(),
      totalWordsStudied: json['totalWordsStudied'] ?? 0,
      totalWordsLearned: json['totalWordsLearned'] ?? 0,
      learningRate: (json['learningRate'] ?? 0).toDouble(),
      lastSessionDate: json['lastSessionDate'] != null
          ? DateTime.tryParse(json['lastSessionDate'])
          : null,
    );
  }
}

/// ===========================================
/// Service: usa /progress/repetitions del backend
/// ===========================================
class VocabularyPracticeService extends BasePracticeService {
  final ApiService _api = ApiService();

  /// Ignorado por BasePracticeService; preferimos construir URLs directas.
  @override
  String get baseEndpoint => 'progress/repetitions';

  String get _base => EnvironmentConfig.fullApiUrl;

  /// Crea una “sesión” (repetition)
  Future<VocabularyPracticeSession?> createVocabularySession({
    required String token,
    required String userId,
    String? chapterId,
    String? episodeId,
    String difficultyLevel = 'beginner',
    List<String>?
    targetWords, // ignorado por repetitions; lo dejamos por compat
  }) async {
    final body = <String, dynamic>{
      if (chapterId != null) 'chapterId': chapterId,
      if (episodeId != null) 'episodeId': episodeId,
      'mode': 'vocabulary', // etiqueta util
      'startedBy': userId,
      'difficultyLevel': difficultyLevel,
    };

    final res = await _api.post(
      '$_base/progress/repetitions',
      token: token,
      body: body,
    );
    if (!res.success) return null;
    return VocabularyPracticeSession.fromRepetitionJson(res.data);
  }

  Future<VocabularyPracticeSession?> getVocabularySession(
    String sessionId,
    String token,
  ) async {
    final res = await _api.get(
      '$_base/progress/repetitions/$sessionId',
      token: token,
    );
    if (!res.success) return null;
    return VocabularyPracticeSession.fromRepetitionJson(res.data);
  }

  /// Actualiza progreso/estado/score de la sesión
  Future<VocabularyPracticeSession?> updateVocabularySession({
    required String sessionId,
    required String token,
    int? progress, // 0..100
    double? score,
    String? status, // 'in_progress' | 'completed'
    int? wordsStudied,
    int? wordsLearned,
    int? correctAnswers,
    int? incorrectAnswers,
    List<StudiedWord>? studiedWords,
  }) async {
    final body = <String, dynamic>{
      if (progress != null) 'progress': progress,
      if (score != null) 'score': score,
      if (status != null) 'status': status,
      // Los campos de vocabulario no existen en repetitions -> opcionalmente guarda en metadata
      if (wordsStudied != null) 'wordsStudied': wordsStudied,
      if (wordsLearned != null) 'wordsLearned': wordsLearned,
      if (correctAnswers != null) 'correctAnswers': correctAnswers,
      if (incorrectAnswers != null) 'incorrectAnswers': incorrectAnswers,
      if (studiedWords != null)
        'studiedWords': studiedWords.map((w) => w.toJson()).toList(),
    };

    final res = await _api.put(
      '$_base/progress/repetitions/$sessionId',
      token: token,
      body: body,
    );
    if (!res.success) return null;
    return VocabularyPracticeSession.fromRepetitionJson(res.data);
  }

  /// Marca la sesión como completada
  Future<bool> completeVocabularySession({
    required String sessionId,
    required String token,
  }) async {
    final res = await _api.post(
      '$_base/progress/repetitions/$sessionId/complete',
      token: token,
      body: {},
    );
    return res.success;
  }

  /// Listado de sesiones por usuario
  Future<List<VocabularyPracticeSession>> getUserVocabularySessions({
    required String userId,
    required String token,
    String? difficultyLevel,
    bool? completed,
    int? limit,
    int? offset,
  }) async {
    final query = <String, String>{
      'userId': userId,
      if (difficultyLevel != null) 'difficultyLevel': difficultyLevel,
      if (completed != null) 'completed': completed.toString(),
      if (limit != null) 'limit': '$limit',
      if (offset != null) 'offset': '$offset',
    };

    final url = Uri.parse(
      '$_base/progress/repetitions',
    ).replace(queryParameters: query).toString();

    final res = await _api.get(url, token: token);
    if (!res.success) return [];

    final raw = res.data;

    List<Map<String, dynamic>> list = [];

    if (raw is Map) {
      final inner = raw['data'];
      if (inner is List) {
        list = inner
            .where((e) => e is Map)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    } else if (raw is List) {
      list = raw
          .where((e) => e is Map)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }

    return list
        .map((item) => VocabularyPracticeSession.fromRepetitionJson(item))
        .toList();
  }

  /// Stats del usuario
  Future<VocabularyStats?> getUserVocabularyStats({
    required String userId,
    required String token,
    String? timeframe,
    String? difficultyLevel,
  }) async {
    final query = <String, String>{
      'userId': userId,
      if (timeframe != null) 'timeframe': timeframe,
      if (difficultyLevel != null) 'difficultyLevel': difficultyLevel,
    };

    final url = Uri.parse(
      '$_base/progress/repetitions/stats',
    ).replace(queryParameters: query).toString();
    final res = await _api.get(url, token: token);
    if (!res.success) return null;
    return VocabularyStats.fromJson(res.data);
  }

  /// Estos endpoints no existen en repetitions; los dejamos NOOP para compatibilidad.
  Future<VocabularyPracticeSession?> studyWord({
    required String sessionId,
    required String token,
    required String word,
    required String meaning,
    required bool isCorrect,
  }) async {
    // Puedes optar por guardar en updateVocabularySession con studiedWords
    return updateVocabularySession(
      sessionId: sessionId,
      token: token,
      correctAnswers: isCorrect ? 1 : 0,
      incorrectAnswers: isCorrect ? 0 : 1,
      studiedWords: [
        StudiedWord(
          word: word,
          meaning: meaning,
          isLearned: isCorrect,
          attempts: 1,
          studiedAt: DateTime.now(),
        ),
      ],
    );
  }

  Future<VocabularyPracticeSession?> reviewWord({
    required String sessionId,
    required String token,
    required String word,
    required bool isCorrect,
  }) async {
    return updateVocabularySession(
      sessionId: sessionId,
      token: token,
      correctAnswers: isCorrect ? 1 : 0,
      incorrectAnswers: isCorrect ? 0 : 1,
    );
  }
}
