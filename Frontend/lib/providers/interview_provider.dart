import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/api_service.dart';
import '../utils/environment_config.dart';
import 'progress_provider.dart';
import '../models/interview_question.dart';

class InterviewProvider with ChangeNotifier {
  final ProgressProvider progressProvider;
  final String chapterId;

  final ApiService _api = ApiService();

  // ====== Estado interno ======
  final List<InterviewQuestion> _questions = [];
  int _currentQuestionIndex = 0;

  // Respuestas por pregunta (index -> answer)
  final Map<int, String> _answers = {};

  // Índices de preguntas ya enviadas / contestadas
  final Set<int> _submittedIndices = {};

  // Feedback de la IA por pregunta (index -> feedback)
  final Map<int, String> _feedbackByIndex = {};

  // Grabación (solo estado visual por ahora)
  bool _isRecording = false;

  bool _isSubmitting = false;

  InterviewProvider({
    required this.progressProvider,
    required this.chapterId,
  }) {
    _initQuestions();
  }

  // ====== Getters públicos usados por la UI ======

  List<InterviewQuestion> get questions => List.unmodifiable(_questions);

  int get currentQuestionIndex => _currentQuestionIndex;

  InterviewQuestion get currentQuestion => _questions[_currentQuestionIndex];

  String get currentAnswer => _answers[_currentQuestionIndex] ?? '';

  bool get isRecording => _isRecording;

  /// La pregunta actual ya fue enviada (submit)
  bool get currentQuestionAnswered =>
      _submittedIndices.contains(_currentQuestionIndex);

  bool get isAnswerSubmitted => currentQuestionAnswered;

  /// Progreso 0..1
  double get progress =>
      _questions.isEmpty ? 0.0 : _submittedIndices.length / _questions.length;

  /// Progreso en %
  double get completionPercentage => progress * 100;

  /// Entrevista terminada cuando todas están respondidas
  bool get isInterviewComplete =>
      _questions.isNotEmpty && _submittedIndices.length == _questions.length;

  bool get isLastQuestion =>
      _questions.isNotEmpty &&
      _currentQuestionIndex >= _questions.length - 1;

  /// Respuestas en orden de pregunta
  List<String> get submittedAnswers {
    final sorted = _submittedIndices.toList()..sort();
    return sorted.map((i) => _answers[i] ?? '').toList();
  }

  /// mapa inmutable índice -> respuesta
  Map<int, String> get answersByIndex => Map.unmodifiable(_answers);

  /// conjunto inmutable de índices enviados
  Set<int> get submittedQuestionIndices =>
      Set.unmodifiable(_submittedIndices);

  /// Feedback de la IA por pregunta
  Map<int, String> get feedbackByIndex => Map.unmodifiable(_feedbackByIndex);

  /// Feedback de la pregunta actual (por si lo necesitas en otro sitio)
  String? get lastFeedback => _feedbackByIndex[_currentQuestionIndex];

  bool get isSubmitting => _isSubmitting;

  String get randomSampleAnswer {
    final q = currentQuestion;
    switch (q.category.toLowerCase()) {
      case 'introductions':
        return 'Hi, my name is Alex. I have three years of experience as a mobile developer, mainly working with Flutter and backend services in Node.js.';
      case 'experience':
        return 'In my last role, I worked on a language learning app where I implemented spaced repetition, chapter-based progress, and integrated an AI assistant for personalized feedback.';
      case 'strengths':
        return 'My main strengths are problem solving, clean architecture, and communication with both technical and non-technical team members.';
      default:
        return 'I have relevant experience for this role and I am very motivated to keep learning and improving my skills.';
    }
  }

  // ====== Inicialización de preguntas (local, sin DB) ======

  void _initQuestions() {
    _questions.addAll([
      InterviewQuestion(
        question:
            'Tell me about yourself and your experience with mobile development.',
        category: 'Introductions',
      ),
      InterviewQuestion(
        question:
            'Describe a challenging bug or issue you faced in a recent project and how you solved it.',
        category: 'Experience',
      ),
      InterviewQuestion(
        question:
            'What are your main strengths as a developer and what would you like to improve?',
        category: 'Strengths',
      ),
      InterviewQuestion(
        question:
            'Why are you interested in working on language learning or educational apps?',
        category: 'Motivation',
      ),
    ]);

    _currentQuestionIndex = 0;
    _answers.clear();
    _submittedIndices.clear();
    _feedbackByIndex.clear();
    _isRecording = false;
    _isSubmitting = false;

    notifyListeners();
  }

  // ====== Manejo de respuesta actual ======

  void updateAnswer(String value) {
    _answers[_currentQuestionIndex] = value;
    // Si la edita, borramos feedback y estado enviado para esa pregunta
    _submittedIndices.remove(_currentQuestionIndex);
    _feedbackByIndex.remove(_currentQuestionIndex);
    notifyListeners();
  }

  // ====== Navegación entre preguntas ======

  void nextQuestion() {
    if (_questions.isEmpty || isLastQuestion) return;
    _currentQuestionIndex++;
    notifyListeners();
  }

  void previousQuestion() {
    if (_questions.isEmpty || _currentQuestionIndex == 0) return;
    _currentQuestionIndex--;
    notifyListeners();
  }

  // ====== Grabación (solo estado visual) ======

  void startRecording() {
    _isRecording = true;
    notifyListeners();
  }

  void stopRecording() {
    _isRecording = false;
    notifyListeners();
  }

  // ====== Enviar respuesta al backend (Nest + Ollama) ======

  Future<void> submitAnswer({String language = 'en'}) async {
    final trimmed = currentAnswer.trim();
    if (trimmed.length < 10) {
      return;
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      final token = await _getToken();
      final questionText = currentQuestion.question;

      final res = await _api.post(
        '${EnvironmentConfig.fullApiUrl}/interview/feedback',
        token: token,
        withCredentials: true,
        body: {
          'question': questionText,
          'answer': trimmed,
          'language': language,
        },
      );

      String feedbackText;

      if (res.success && res.data is Map) {
        final map = res.data as Map;
        final data = map['data'] ?? map;

        feedbackText =
            data['feedback']?.toString() ?? 'No feedback received from AI.';
        _submittedIndices.add(_currentQuestionIndex);
      } else {
        feedbackText = 'Error: ${res.message}';
      }

      _feedbackByIndex[_currentQuestionIndex] = feedbackText;

      // Aquí podrías usar progressProvider para actualizar progreso global
      // progressProvider.updateInterviewProgress(chapterId, progress);

    } catch (e) {
      final msg = 'Error sending answer: $e';
      _feedbackByIndex[_currentQuestionIndex] = msg;
      if (kDebugMode) {
        print(msg);
      }
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  // ====== Helpers privados ======

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }
}
