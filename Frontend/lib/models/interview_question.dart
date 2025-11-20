class InterviewQuestion {
  final String question;
  final String category;

  const InterviewQuestion({
    required this.question,
    required this.category,
  });

  // Opcional: por si después quieres serializar
  factory InterviewQuestion.fromJson(Map<String, dynamic> json) {
    return InterviewQuestion(
      question: json['question']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'question': question,
      'category': category,
    };
  }
}
