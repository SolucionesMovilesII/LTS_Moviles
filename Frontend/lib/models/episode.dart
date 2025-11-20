import 'package:flutter/material.dart';

enum EpisodeDifficulty {
  beginner(color: Color(0xFF4CAF50), name: "Principiante"),
  easy(color: Color(0xFF388E3C), name: "Fácil"),
  intermediate(color: Color(0xFF1B5E20), name: "Intermedio"),
  hard(color: Color(0xFFFF9800), name: "Difícil"),
  expert(color: Color(0xFFF44336), name: "Experto");

  const EpisodeDifficulty({
    required this.color,
    required this.name,
  });

  final Color color;
  final String name;

  static EpisodeDifficulty fromApiString(String? s) {
    switch ((s ?? '').toLowerCase()) {
      case 'beginner':
      case 'principiante':
        return EpisodeDifficulty.beginner;
      case 'easy':
      case 'facil':
      case 'fácil':
        return EpisodeDifficulty.easy;
      case 'intermediate':
      case 'intermedio':
        return EpisodeDifficulty.intermediate;
      case 'hard':
      case 'dificil':
      case 'difícil':
        return EpisodeDifficulty.hard;
      case 'expert':
      case 'experto':
        return EpisodeDifficulty.expert;
      default:
        return EpisodeDifficulty.beginner;
    }
  }
}

enum EpisodeStatus {
  completed,
  current,
  locked,
}

class EpisodeStatusHelpers {
  static EpisodeStatus fromApiString(String? s) {
    switch ((s ?? '').toLowerCase()) {
      case 'completed':
      case 'complete':
      case 'done':
        return EpisodeStatus.completed;
      case 'current':
      case 'in_progress':
      case 'unlocked':
        return EpisodeStatus.current;
      case 'locked':
      default:
        return EpisodeStatus.locked;
    }
  }

  static String toApiString(EpisodeStatus status) {
    switch (status) {
      case EpisodeStatus.completed:
        return 'completed';
      case EpisodeStatus.current:
        return 'current';
      case EpisodeStatus.locked:
        return 'locked';
    }
  }
}

class Episode {
  final int id;
  final String title;
  final EpisodeDifficulty difficulty;
  final EpisodeStatus status;
  final String? description;
  final double progress;

  /// Payload crudo del ítem de vocabulario (para pintar detalles en EpisodeScreen)
  final Map<String, dynamic>? raw;

  const Episode({
    required this.id,
    required this.title,
    required this.difficulty,
    required this.status,
    this.description,
    required this.progress,
    this.raw,
  });

  /// --- Helpers visuales ---
  IconData get statusIcon {
    switch (status) {
      case EpisodeStatus.completed:
        return Icons.check;
      case EpisodeStatus.current:
        return Icons.play_arrow;
      case EpisodeStatus.locked:
        return Icons.lock;
    }
  }

  Color get statusIconColor {
    switch (status) {
      case EpisodeStatus.completed:
      case EpisodeStatus.current:
        return Colors.white;
      case EpisodeStatus.locked:
        return Colors.grey.shade600;
    }
  }

  Color get textColor {
    switch (status) {
      case EpisodeStatus.completed:
      case EpisodeStatus.current:
        return Colors.black;
      case EpisodeStatus.locked:
        return Colors.grey.shade600;
    }
  }

  /// --- FACTORIES ---
  /// Factory genérica (tu antigua) por si en algún endpoint realmente viene "title/description/difficulty/status"
  factory Episode.fromApi(Map<String, dynamic> json) {
    final rawId = json['id'];
    final intId = (rawId is int) ? rawId : int.tryParse(rawId?.toString() ?? '0') ?? 0;

    final diffStr = (json['difficulty'] ?? json['level'])?.toString();
    final statusStr = json['status']?.toString();

    final rawProgress = json['progress'];
    final double parsedProgress = switch (rawProgress) {
      int v => v.toDouble(), // si viene 0..100, normaliza tú si quieres
      double v => v,
      _ => 0.0,
    };

    return Episode(
      id: intId,
      title: json['title']?.toString() ?? 'Episodio',
      description: json['description']?.toString(),
      difficulty: EpisodeDifficulty.fromApiString(diffStr),
      status: EpisodeStatusHelpers.fromApiString(statusStr),
      progress: parsedProgress,
      raw: Map<String, dynamic>.from(json),
    );
  }

  /// Factory específica para ítems de vocabulario (respuesta de /vocab/chapters/{id}/vocabulary)
  /// - `localId` es un índice entero local (0..N-1) para poder usar int como id en tu UI.
  factory Episode.fromVocabItem(Map<String, dynamic> json, {required int localId}) {
    final diffStr = json['difficulty']?.toString() ?? 'easy';
    // Normalmente el status no viene; lo marcamos locked por defecto y luego desbloqueamos el primero desde el provider
    final statusStr = json['status']?.toString(); // por si algún día viene

    return Episode(
      id: localId,
      title: (json['englishTerm'] ?? 'Episode').toString(),
      description: (json['definition'] ?? '').toString(),
      difficulty: EpisodeDifficulty.fromApiString(diffStr),
      status: EpisodeStatusHelpers.fromApiString(statusStr), // si no viene, locked
      progress: 0.0,
      raw: Map<String, dynamic>.from(json),
    );
  }

  /// Alias
  factory Episode.fromJson(Map<String, dynamic> json) => Episode.fromApi(json);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'difficulty': difficulty.name.toLowerCase(),
      'status': EpisodeStatusHelpers.toApiString(status),
      'progress': progress,
      if (raw != null) 'raw': raw,
    };
  }

  Episode copyWith({
    int? id,
    String? title,
    EpisodeDifficulty? difficulty,
    EpisodeStatus? status,
    String? description,
    double? progress,
    Map<String, dynamic>? raw,
  }) {
    return Episode(
      id: id ?? this.id,
      title: title ?? this.title,
      difficulty: difficulty ?? this.difficulty,
      status: status ?? this.status,
      description: description ?? this.description,
      progress: progress ?? this.progress,
      raw: raw ?? this.raw,
    );
  }

  /// --- Getters cómodos para EpisodeScreen ---
  String get englishTerm => (raw?['englishTerm'] ?? title).toString();
  String get spanishTranslation => (raw?['spanishTranslation'] ?? '').toString();
  String get definition => (raw?['definition'] ?? description ?? '').toString();
  String get exampleSentence => (raw?['exampleSentence'] ?? '').toString();
  String get exampleTranslation => (raw?['exampleTranslation'] ?? '').toString();
  String get pronunciation => (raw?['pronunciation'] ?? '').toString();
  List<String> get tags =>
      (raw?['tags'] is List) ? List<String>.from(raw!['tags']) : const <String>[];

  /// --- Mocks para pruebas ---
  static List<Episode> getSampleEpisodes() {
    return const [
      Episode(
        id: 1,
        title: "Episodio 1",
        difficulty: EpisodeDifficulty.beginner,
        status: EpisodeStatus.completed,
        progress: 1.0,
      ),
      Episode(
        id: 2,
        title: "Episodio 2",
        difficulty: EpisodeDifficulty.easy,
        status: EpisodeStatus.completed,
        progress: 1.0,
      ),
      Episode(
        id: 3,
        title: "Episodio 3",
        difficulty: EpisodeDifficulty.intermediate,
        status: EpisodeStatus.completed,
        progress: 1.0,
      ),
      Episode(
        id: 4,
        title: "Episodio 4",
        difficulty: EpisodeDifficulty.hard,
        status: EpisodeStatus.current,
        progress: 0.6,
      ),
      Episode(
        id: 5,
        title: "Episodio 5",
        difficulty: EpisodeDifficulty.expert,
        status: EpisodeStatus.locked,
        progress: 0.0,
      ),
    ];
  }
}
