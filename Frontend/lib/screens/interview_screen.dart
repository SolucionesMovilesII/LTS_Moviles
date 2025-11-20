import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/interview_provider.dart';
import '../providers/progress_provider.dart';

class InterviewScreen extends StatelessWidget {
  final String chapterId;

  const InterviewScreen({
    super.key,
    this.chapterId = 'interview-chapter-1',
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => InterviewProvider(
        progressProvider: Provider.of<ProgressProvider>(context, listen: false),
        chapterId: chapterId,
      ),
      child: const _InterviewChatContent(),
    );
  }
}

class _InterviewChatContent extends StatefulWidget {
  const _InterviewChatContent();

  @override
  State<_InterviewChatContent> createState() => _InterviewChatContentState();
}

class _InterviewChatContentState extends State<_InterviewChatContent> {
  final TextEditingController _answerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _answerController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _submitAnswer(BuildContext context) async {
    final provider = context.read<InterviewProvider>();
    final text = provider.currentAnswer.trim();

    if (text.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please write at least 10 characters.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      await provider.submitAnswer(language: 'en');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Answer submitted!'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.green,
        ),
      );

      // si quieres avanzar automáticamente a la siguiente pregunta:
      if (!provider.isInterviewComplete && !provider.isLastQuestion) {
        provider.nextQuestion();
      }

      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('There was an error. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Interview'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
        actions: [
          Consumer<InterviewProvider>(
            builder: (context, interviewProvider, child) {
              return Container(
                margin: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    '${interviewProvider.completionPercentage.toStringAsFixed(0)}%',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Consumer<InterviewProvider>(
        builder: (context, provider, child) {
          // sincronizar TextField
          if (_answerController.text != provider.currentAnswer) {
            _answerController.text = provider.currentAnswer;
            _answerController.selection = TextSelection.fromPosition(
              TextPosition(offset: _answerController.text.length),
            );
          }

          final questions = provider.questions;
          final answersByIndex = provider.answersByIndex;
          final submittedIndices = provider.submittedQuestionIndices;
          final feedbackByIndex = provider.feedbackByIndex;

          final messages = <_ChatMessage>[];

          for (int i = 0; i < questions.length; i++) {
            final q = questions[i];

            // 🤖 pregunta
            messages.add(
              _ChatMessage(
                isUser: false,
                text: q.question,
                isCurrent: i == provider.currentQuestionIndex,
              ),
            );

            // 🧑‍💻 respuesta usuario (si ya enviada)
            final userAnswer = answersByIndex[i]?.trim() ?? '';
            final isAnswered = submittedIndices.contains(i);
            if (userAnswer.isNotEmpty && isAnswered) {
              messages.add(
                _ChatMessage(
                  isUser: true,
                  text: userAnswer,
                ),
              );
            }

            // 🤖 feedback IA
            final fb = feedbackByIndex[i]?.trim() ?? '';
            if (fb.isNotEmpty) {
              messages.add(
                _ChatMessage(
                  isUser: false,
                  text: fb,
                  isFeedback: true,
                ),
              );
            }
          }

          if (provider.isSubmitting) {
            messages.add(
              const _ChatMessage(
                isUser: false,
                text: 'Thinking about your answer...',
                isSystem: true,
              ),
            );
          }

          if (provider.isInterviewComplete) {
            messages.add(
              const _ChatMessage(
                isUser: false,
                text:
                    'Great job! You have completed all the interview questions. 🎉',
                isSystem: true,
              ),
            );
          }

          _scrollToBottom();

          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    return _ChatBubble(message: msg);
                  },
                ),
              ),
              if (!provider.isInterviewComplete) _buildInputArea(context),
            ],
          );
        },
      ),
    );
  }

  Widget _buildInputArea(BuildContext context) {
    final provider = context.watch<InterviewProvider>();
    final theme = Theme.of(context);

    final canSend =
        provider.currentAnswer.trim().length >= 10 && !provider.isSubmitting;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: theme.colorScheme.outline.withValues(alpha: 0.2),
            ),
          ),
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: provider.isSubmitting
                  ? null
                  : provider.isRecording
                      ? provider.stopRecording
                      : provider.startRecording,
              icon: Icon(
                provider.isRecording ? Icons.stop : Icons.mic,
                color: provider.isRecording
                    ? Colors.red
                    : theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                controller: _answerController,
                minLines: 1,
                maxLines: 4,
                enabled: !provider.isSubmitting,
                decoration: InputDecoration(
                  hintText: 'Type your answer...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest,
                ),
                onChanged: provider.updateAnswer,
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: canSend ? () => _submitAnswer(context) : null,
              icon: provider.isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              style: IconButton.styleFrom(
                backgroundColor: canSend
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline.withValues(alpha: 0.3),
                foregroundColor: theme.colorScheme.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===== MODELO LOCAL PARA MENSAJE DE CHAT =====

class _ChatMessage {
  final bool isUser;
  final String text;
  final bool isCurrent;
  final bool isFeedback;
  final bool isSystem;

  const _ChatMessage({
    required this.isUser,
    required this.text,
    this.isCurrent = false,
    this.isFeedback = false,
    this.isSystem = false,
  });
}

// ===== WIDGET BURBUJA =====

class _ChatBubble extends StatelessWidget {
  final _ChatMessage message;

  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;

    Color bubbleColor;
    Color textColor;
    Alignment alignment;
    CrossAxisAlignment columnAlign;
    BorderRadius radius;

    if (message.isSystem) {
      bubbleColor = theme.colorScheme.primaryContainer;
      textColor = theme.colorScheme.onPrimaryContainer;
      alignment = Alignment.center;
      columnAlign = CrossAxisAlignment.center;
      radius = BorderRadius.circular(16);
    } else if (isUser) {
      bubbleColor = theme.colorScheme.primary;
      textColor = theme.colorScheme.onPrimary;
      alignment = Alignment.centerRight;
      columnAlign = CrossAxisAlignment.end;
      radius = const BorderRadius.only(
        topLeft: Radius.circular(16),
        topRight: Radius.circular(16),
        bottomLeft: Radius.circular(16),
      );
    } else {
      bubbleColor = message.isFeedback
          ? theme.colorScheme.secondaryContainer
          : theme.colorScheme.surfaceContainerHighest;
      textColor = message.isFeedback
          ? theme.colorScheme.onSecondaryContainer
          : theme.colorScheme.onSurface;
      alignment = Alignment.centerLeft;
      columnAlign = CrossAxisAlignment.start;
      radius = const BorderRadius.only(
        topLeft: Radius.circular(16),
        topRight: Radius.circular(16),
        bottomRight: Radius.circular(16),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: radius,
          ),
          child: Column(
            crossAxisAlignment: columnAlign,
            children: [
              if (!isUser && !message.isSystem) ...[
                Text(
                  message.isFeedback ? 'AI Feedback' : 'Interviewer',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: textColor.withOpacity(0.8),
                  ),
                ),
                const SizedBox(height: 2),
              ],
              if (isUser) ...[
                Text(
                  'You',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: textColor.withOpacity(0.9),
                  ),
                ),
                const SizedBox(height: 2),
              ],
              Text(
                message.text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: textColor,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
