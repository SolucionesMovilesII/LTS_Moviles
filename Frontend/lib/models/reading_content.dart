import 'package:flutter/foundation.dart';
import 'reading_highlighted_word.dart';

class ReadingContent {
  final String id;
  final String readingChapterId;
  final String title;
  final List<String> content; // páginas
  final List<ReadingHighlightedWord> highlightedWords;
  final int totalPages;
  final int? estimatedReadingTime;
  final String? topic;
  final String level; // BASIC / INTERMEDIATE / ADVANCED

  ReadingContent({
    required this.id,
    required this.readingChapterId,
    required this.title,
    required this.content,
    required this.highlightedWords,
    required this.totalPages,
    this.estimatedReadingTime,
    this.topic,
    required this.level,
  });

  factory ReadingContent.fromJson(Map<String, dynamic> json) {
    // Normaliza content -> List<String>
    List<String> _parseContent(dynamic raw) {
      if (raw == null) return <String>[];
      if (raw is String) return <String>[raw];
      if (raw is List) {
        return raw.where((e) => e != null).map((e) => e.toString()).toList(growable: false);
      }
      return <String>[];
    }

    // Normaliza highlightedWords -> List<ReadingHighlightedWord>
    List<ReadingHighlightedWord> _parseHW(dynamic raw) {
      if (raw == null) return <ReadingHighlightedWord>[];
      if (raw is List) {
        return raw.map((item) {
          try {
            if (item is Map<String, dynamic>) {
              return ReadingHighlightedWord.fromJson(item);
            } else if (item is Map) {
              final m = item.map((k, v) => MapEntry(k.toString(), v));
              return ReadingHighlightedWord.fromJson(m as Map<String, dynamic>);
            } else if (item is String) {
              return ReadingHighlightedWord(word: item, page: 1);
            } else {
              return ReadingHighlightedWord(word: item.toString(), page: 1);
            }
          } catch (e) {
            debugPrint('HW parse error: $e -> $item');
            return ReadingHighlightedWord(word: item.toString(), page: 1);
          }
        }).toList(growable: false);
      }
      return <ReadingHighlightedWord>[
        ReadingHighlightedWord(word: raw.toString(), page: 1)
      ];
    }

    final content = _parseContent(json['content']);
    final highlighted = _parseHW(json['highlightedWords']);

    final id = (json['id'] ?? '').toString();
    final readingChapterId = (json['readingChapterId'] ?? '').toString();
    final title = (json['title'] ?? '').toString();
    final level = (json['level'] ?? '').toString();
    final topic = json['topic']?.toString();

    final rawTotalPages = json['totalPages'];
    int totalPages;
    if (rawTotalPages is int && rawTotalPages > 0) {
      totalPages = rawTotalPages;
    } else {
      totalPages = content.isNotEmpty ? content.length : 0;
    }

    final estimatedReadingTime =
        json['estimatedReadingTime'] is int ? json['estimatedReadingTime'] as int : null;

    debugPrint(
      '[ReadingContent.fromJson] id=$id chapter=$readingChapterId title="$title" '
      'level="$level" pages=${content.length} totalPages=$totalPages highlighted=${highlighted.length}',
    );

    return ReadingContent(
      id: id,
      readingChapterId: readingChapterId,
      title: title,
      content: content,
      highlightedWords: highlighted,
      totalPages: totalPages,
      estimatedReadingTime: estimatedReadingTime,
      topic: topic,
      level: level,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'readingChapterId': readingChapterId,
      'title': title,
      'content': content,
      'highlightedWords': highlightedWords.map((w) => w.toJson()).toList(),
      'totalPages': totalPages,
      'estimatedReadingTime': estimatedReadingTime,
      'topic': topic,
      'level': level,
    };
  }
}
