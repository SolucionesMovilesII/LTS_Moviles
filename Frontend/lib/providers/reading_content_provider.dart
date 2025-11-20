import 'package:english_app/models/reading_highlighted_word.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import '../models/reading_content.dart'; // Contiene ReadingContent + ReadingHighlightedWord
import '../models/reading_quiz_question.dart';
import '../utils/environment_config.dart';
import 'auth_provider.dart';

enum ReadingContentState {
  initial,
  loading,
  loaded,
  error,
}

class ReadingContentProvider with ChangeNotifier {
  final AuthProvider _authProvider;

  ReadingContentState _state = ReadingContentState.initial;
  ReadingContent? _content;
  List<ReadingQuizQuestion> _quizQuestions = [];
  String? _errorMessage;

  // Reading progress state
  int _currentPage = 0;
  bool _isQuizMode = false;
  bool _isLoadingQuiz = false;
  int _currentQuestionIndex = 0;
  List<int?> _userAnswers = [];
  int _score = 0;

  // New quiz flow state
  bool _showHint = false;
  bool _hasAttemptedOnce = false;
  List<bool> _questionAnsweredCorrectly = [];
  int _wrongAnswersCount = 0;

  ReadingContentProvider(this._authProvider);

  // Getters
  ReadingContentState get state => _state;
  ReadingContent? get content => _content;
  List<ReadingQuizQuestion> get quizQuestions => _quizQuestions;
  String? get errorMessage => _errorMessage;

  int get currentPage => _currentPage;
  int get totalPages => _content?.totalPages ?? 0;
  bool get isQuizMode => _isQuizMode;
  bool get isLoadingQuiz => _isLoadingQuiz;
  int get currentQuestionIndex => _currentQuestionIndex;
  int get totalQuestions => _quizQuestions.length;
  List<int?> get userAnswers => _userAnswers;
  int get score => _score;
  bool get showHint => _showHint;
  bool get hasAttemptedOnce => _hasAttemptedOnce;
  int get wrongAnswersCount => _wrongAnswersCount;

  int? _selectedAnswerIndex;
  int? get selectedAnswerIndex => _selectedAnswerIndex;

  bool _showCorrectAnswer = false;
  bool get showCorrectAnswer => _showCorrectAnswer;

  bool get isLoading => _state == ReadingContentState.loading;
  bool get hasError => _state == ReadingContentState.error;
  bool get isLoaded => _state == ReadingContentState.loaded;
  bool get isLastPage => _currentPage == totalPages - 1;
  bool get isLastQuestion => _currentQuestionIndex == totalQuestions - 1;
  bool get isQuizCompleted => _userAnswers.isNotEmpty && !_userAnswers.contains(null);

  String get currentPageContent {
    final c = _content;
    if (c == null) return '';
    if (c.content.isEmpty) return '';
    if (_currentPage < 0 || _currentPage >= c.content.length) return '';
    return c.content[_currentPage];
  }

  List<ReadingHighlightedWord> get currentPageHighlightedWords {
    if (_content == null) return [];
    return _content!.highlightedWords.where((w) => w.page == _currentPage + 1).toList();
  }

  ReadingQuizQuestion? get currentQuestion {
    if (_quizQuestions.isEmpty || _currentQuestionIndex >= _quizQuestions.length) {
      return null;
    }
    return _quizQuestions[_currentQuestionIndex];
  }

  /// Fetch reading content for a chapter
  Future<void> fetchContent(String chapterId) async {
    if (!_authProvider.isAuthenticated || _authProvider.token == null) {
      _state = ReadingContentState.error;
      _errorMessage = 'User not authenticated';
      notifyListeners();
      return;
    }

    _state = ReadingContentState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final uri = Uri.parse('${EnvironmentConfig.fullApiUrl}/reading/chapters/$chapterId/content');

      final response = await http
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer ${_authProvider.token}',
              'Origin': EnvironmentConfig.apiBaseUrl,
              'X-Requested-With': 'XMLHttpRequest',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final body = response.body;
        debugPrint('READING API raw body: $body');

        final jsonData = json.decode(body);
        debugPrint('jsonData type: ${jsonData.runtimeType}');
        debugPrint('jsonData keys: ${jsonData is Map ? jsonData.keys.toList() : jsonData}');

        // 🟢 NO ReadingContentResponse: tomamos data y parseamos directo
        final data = jsonData['data'] as Map<String, dynamic>;
        // Logs de diagnóstico
        debugPrint('data type: ${data.runtimeType}');
        debugPrint('data keys: ${data.keys.toList()}');
        debugPrint('id: ${data['id']}  type: ${data['id']?.runtimeType}');
        debugPrint('readingChapterId: ${data['readingChapterId']}  type: ${data['readingChapterId']?.runtimeType}');
        debugPrint('title: ${data['title']}  type: ${data['title']?.runtimeType}');
        debugPrint('level: ${data['level']}  type: ${data['level']?.runtimeType}');
        debugPrint('content type: ${data['content']?.runtimeType}');
        if (data['content'] is List && (data['content'] as List).isNotEmpty) {
          debugPrint('content[0] type: ${(data['content'] as List)[0]?.runtimeType}');
          debugPrint('content[0] value: ${(data['content'] as List)[0]}');
        }
        debugPrint('highlightedWords type: ${data['highlightedWords']?.runtimeType}');
        if (data['highlightedWords'] is List && (data['highlightedWords'] as List).isNotEmpty) {
          debugPrint('highlightedWords[0] type: ${(data['highlightedWords'] as List)[0]?.runtimeType}');
          debugPrint('highlightedWords[0] value: ${(data['highlightedWords'] as List)[0]}');
        }

        _content = ReadingContent.fromJson(data);

        // Normalizar totalPages si viniera 0 o null
        if (_content!.totalPages <= 0 && _content!.content.isNotEmpty) {
          _content = ReadingContent(
            id: _content!.id,
            readingChapterId: _content!.readingChapterId,
            title: _content!.title,
            content: _content!.content,
            highlightedWords: _content!.highlightedWords,
            totalPages: _content!.content.length,
            estimatedReadingTime: _content!.estimatedReadingTime,
            topic: _content!.topic,
            level: _content!.level,
          );
        }

        if (_content!.content.isEmpty || _content!.totalPages == 0) {
          _state = ReadingContentState.error;
          _errorMessage = 'No hay contenido para este capítulo.';
          notifyListeners();
          return;
        }

        _currentPage = 0;
        _isQuizMode = false;

        _state = ReadingContentState.loaded;
        _errorMessage = null;
      } else if (response.statusCode == 401) {
        // Renovar token y reintentar
        final refreshSuccess = await _authProvider.refreshToken();
        if (refreshSuccess) {
          await fetchContent(chapterId);
          return;
        } else {
          _state = ReadingContentState.error;
          _errorMessage = 'Session expired. Please login again.';
        }
      } else {
        _state = ReadingContentState.error;
        _errorMessage = 'Failed to load content: ${response.statusCode}';
      }
    } catch (e) {
      _state = ReadingContentState.error;
      _errorMessage = 'Network error: $e';
    }

    notifyListeners();
  }

  /// Fetch quiz questions for current chapter with improved error handling
  Future<bool> fetchQuizQuestions() async {
    if (_content == null || !_authProvider.isAuthenticated || _authProvider.token == null) {
      _errorMessage = 'Content not loaded or user not authenticated';
      notifyListeners();
      return false;
    }

    _isLoadingQuiz = true;
    notifyListeners();

    try {
      int retryCount = 0;
      const maxRetries = 2;
      bool success = false;

      while (retryCount <= maxRetries && !success) {
        try {
          final response = await http
              .get(
                Uri.parse('${EnvironmentConfig.fullApiUrl}/reading/chapters/${_content!.readingChapterId}/quiz'),
                headers: {
                  'Authorization': 'Bearer ${_authProvider.token}',
                  'Origin': EnvironmentConfig.apiBaseUrl,
                  'X-Requested-With': 'XMLHttpRequest',
                },
              )
              .timeout(const Duration(seconds: 10));

          if (response.statusCode == 200) {
            final jsonData = json.decode(response.body);
            final questionsResponse = ReadingQuizQuestionsResponse.fromJson(jsonData);

            if (questionsResponse.questions.isEmpty) {
              _errorMessage = 'No quiz questions available for this chapter';
              success = false;
              break;
            }

            _quizQuestions = questionsResponse.questions;
            _userAnswers = List.filled(_quizQuestions.length, null);
            _questionAnsweredCorrectly = List.filled(_quizQuestions.length, false);
            _currentQuestionIndex = 0;
            _score = 0;
            _isQuizMode = true;
            _showHint = false;
            _hasAttemptedOnce = false;
            _selectedAnswerIndex = null;
            _showCorrectAnswer = false;

            _errorMessage = null;
            success = true;
            debugPrint('INTEGRATION TEST: fetchQuiz - SUCCESS');
            break;
          } else if (response.statusCode == 401) {
            try {
              final refreshSuccess = await _authProvider.refreshToken();
              if (!refreshSuccess) {
                _errorMessage = 'Error al renovar el token de acceso';
                success = false;
                break;
              }
            } catch (e) {
              debugPrint('Error al renovar token: $e');
              _errorMessage = 'Error al renovar el token de acceso';
              success = false;
              break;
            }
            retryCount++;
          } else {
            _errorMessage = 'Failed to load quiz questions: ${response.statusCode}';
            success = false;
            break;
          }
        } catch (e) {
          retryCount++;
          if (retryCount > maxRetries) {
            _errorMessage = 'Network error after multiple attempts: $e';
            success = false;
          }
          await Future.delayed(Duration(milliseconds: 500 * retryCount));
        }
      }

      return success;
    } catch (e) {
      _errorMessage = 'Unexpected error: $e';
      return false;
    } finally {
      _isLoadingQuiz = false;
      notifyListeners();
    }
  }

  /// Navigate to next page
  void nextPage() {
    final pages = totalPages;
    if (pages <= 0) return;
    if (_currentPage < pages - 1) {
      _currentPage++;
    } else {
      _currentPage = pages - 1; // clamp
    }
    notifyListeners();
  }

  /// Navigate to previous page
  void previousPage() {
    if (totalPages <= 0) return;
    if (_currentPage > 0) {
      _currentPage--;
    } else {
      _currentPage = 0; // clamp
    }
    notifyListeners();
  }

  /// Go to specific page
  void goToPage(int pageIndex) {
    final pages = totalPages;
    if (pages <= 0) return;
    if (pageIndex >= 0 && pageIndex < pages) {
      _currentPage = pageIndex;
      notifyListeners();
    }
  }

  /// Start quiz mode (called after reading all pages)
  Future<void> startQuiz() async {
    await fetchQuizQuestions();
    _questionAnsweredCorrectly = List.filled(_quizQuestions.length, false);
    _showHint = false;
    _hasAttemptedOnce = false;
    _wrongAnswersCount = 0;
  }

  /// Check if answer is correct using the question's correctAnswer field
  bool checkAnswer(int answerIndex) {
    final question = currentQuestion;
    if (question == null) return false;
    return question.isCorrectAnswer(answerIndex);
  }

  /// Handle answer submission with new flow
  Future<String> submitAnswer(int answerIndex) async {
    _userAnswers[_currentQuestionIndex] = answerIndex;

    final isCorrect = checkAnswer(answerIndex);

    if (isCorrect) {
      _questionAnsweredCorrectly[_currentQuestionIndex] = true;
      _showHint = false;
      _hasAttemptedOnce = false;
      notifyListeners();
      return 'correct';
    } else {
      if (!_hasAttemptedOnce) {
        _showHint = true;
        _hasAttemptedOnce = true;
        _selectedAnswerIndex = answerIndex;
        notifyListeners();
        return 'wrong_first_attempt';
      } else {
        _wrongAnswersCount++;
        _questionAnsweredCorrectly[_currentQuestionIndex] = false;
        _showHint = false;
        _hasAttemptedOnce = false;
        _selectedAnswerIndex = answerIndex;
        notifyListeners();
        return 'wrong_second_attempt';
      }
    }
  }

  /// Move to next question
  void nextQuestion() {
    if (_currentQuestionIndex < totalQuestions - 1) {
      _currentQuestionIndex++;
      _showHint = false;
      _hasAttemptedOnce = false;
      _selectedAnswerIndex = null;
      _showCorrectAnswer = false;
      notifyListeners();
    }
  }

  /// Move to previous question
  void previousQuestion() {
    if (_currentQuestionIndex > 0) {
      _currentQuestionIndex--;
      _showHint = false;
      _hasAttemptedOnce = false;
      _selectedAnswerIndex = null;
      _showCorrectAnswer = false;
      notifyListeners();
    }
  }

  bool isCurrentQuestionCorrect() {
    if (_currentQuestionIndex < _questionAnsweredCorrectly.length) {
      return _questionAnsweredCorrectly[_currentQuestionIndex];
    }
    return false;
  }

  /// Submit quiz
  Future<Map<String, dynamic>> submitQuiz() async {
    if (_content == null || !_authProvider.isAuthenticated || _authProvider.token == null) {
      return {
        'success': false,
        'error': 'No content loaded or user not authenticated',
      };
    }

    final correctAnswers = _questionAnsweredCorrectly.where((c) => c).length;
    _score = correctAnswers;

    try {
      int retryCount = 0;
      const maxRetries = 2;

      while (retryCount <= maxRetries) {
        try {
          final response = await http
              .post(
                Uri.parse('${EnvironmentConfig.fullApiUrl}/reading/chapters/${_content!.readingChapterId}/quiz/submit'),
                headers: {
                  'Authorization': 'Bearer ${_authProvider.token}',
                  'Origin': EnvironmentConfig.apiBaseUrl,
                  'X-Requested-With': 'XMLHttpRequest',
                  'Content-Type': 'application/json',
                },
                body: json.encode({
                  'answers': _userAnswers,
                  'score': _score,
                  'totalQuestions': totalQuestions,
                  'wrongAnswersCount': _wrongAnswersCount
                }),
              )
              .timeout(const Duration(seconds: 10));

          if (response.statusCode == 200 || response.statusCode == 201) {
            final result = json.decode(response.body);
            final data = result['data'];

            _score = data['score'] as int;
            final passed = data['passed'] as bool;

            return {
              'success': true,
              'score': _score,
              'passed': passed,
              'totalQuestions': totalQuestions,
            };
          } else if (response.statusCode == 401) {
            try {
              final refreshSuccess = await _authProvider.refreshToken();
              if (!refreshSuccess) {
                return {'success': false, 'error': 'Error al renovar el token de acceso'};
              }
            } catch (e) {
              debugPrint('Error al renovar token: $e');
              return {'success': false, 'error': 'Error al renovar el token de acceso'};
            }
            retryCount++;
            await Future.delayed(Duration(milliseconds: 500 * retryCount));
          } else {
            return {'success': false, 'error': 'Failed to submit quiz: ${response.statusCode}'};
          }
        } catch (e) {
          retryCount++;
          if (retryCount > maxRetries) {
            return {'success': false, 'error': 'Network error after multiple attempts: $e'};
          }
          await Future.delayed(Duration(milliseconds: 500 * retryCount));
        }
      }

      return {'success': false, 'error': 'Maximum retries exceeded'};
    } catch (e) {
      return {'success': false, 'error': 'Unexpected error: $e'};
    }
  }

  /// Reset provider state
  void reset() {
    _state = ReadingContentState.initial;
    _content = null;
    _quizQuestions = [];
    _errorMessage = null;
    _currentPage = 0;
    _isQuizMode = false;
    _currentQuestionIndex = 0;
    _userAnswers = [];
    _score = 0;
    _showHint = false;
    _hasAttemptedOnce = false;
    _questionAnsweredCorrectly = [];
    _wrongAnswersCount = 0;
    notifyListeners();
  }

  /// Reset only quiz state (for retrying)
  void resetQuiz() {
    _isQuizMode = false;
    _currentQuestionIndex = 0;
    _userAnswers = List.filled(_quizQuestions.length, null);
    _score = 0;
    _showHint = false;
    _hasAttemptedOnce = false;
    _questionAnsweredCorrectly = List.filled(_quizQuestions.length, false);
    _wrongAnswersCount = 0;
    _selectedAnswerIndex = null;
    _showCorrectAnswer = false;
    notifyListeners();
  }

  /// Reset quiz and retry
  Future<void> resetQuizAndRetry() async {
    _userAnswers = List.filled(_quizQuestions.length, null);
    _currentQuestionIndex = 0;
    _score = 0;
    _showHint = false;
    _hasAttemptedOnce = false;
    _selectedAnswerIndex = null;
    _showCorrectAnswer = false;
    _wrongAnswersCount = 0;
    _questionAnsweredCorrectly = List.filled(_quizQuestions.length, false);
    notifyListeners();
  }

  /// Set the selected answer (for immediate visual feedback)
  void setSelectedAnswer(int index) {
    _selectedAnswerIndex = index;
    notifyListeners();
  }

  /// Show the correct answer after second wrong attempt
  void displayCorrectAnswer() {
    _showCorrectAnswer = true;
    notifyListeners();

    Future.delayed(const Duration(milliseconds: 1500), () {
      _showCorrectAnswer = false;
      notifyListeners();
    });
  }
}
