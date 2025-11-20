class ReadingHighlightedWord {
  final String word;
  final int page;
  final String? definition; // opcional: algunos endpoints no lo envían

  ReadingHighlightedWord({
    required this.word,
    required this.page,
    this.definition,
  });

  factory ReadingHighlightedWord.fromJson(Map<String, dynamic> json) {
    return ReadingHighlightedWord(
      word: (json['word'] ?? '').toString(),
      page: (json['page'] is int)
          ? json['page'] as int
          : int.tryParse('${json['page']}') ?? 1,
      definition: json['definition']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'word': word,
      'page': page,
      if (definition != null) 'definition': definition,
    };
  }
}
