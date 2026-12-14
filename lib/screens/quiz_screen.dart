import 'package:flutter/material.dart';
import '../ads/ad_service.dart';
import '../data/question_repository.dart';
import '../models/question.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_center.dart';
import '../widgets/trail_logo.dart';
import '../widgets/trail_progress.dart';
import 'results_screen.dart';

class QuizScreen extends StatefulWidget {
  final Topic topic;
  final Difficulty difficulty;

  const QuizScreen({super.key, required this.topic, required this.difficulty});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  List<Question>? _questions; // null until loaded from the database
  QuizCategory? _category; // colours and icon for the question card
  bool _loadFailed = false;
  int _index = 0;
  int? _selected; // option index the user picked for the current question
  int _correctCount = 0;
  bool _finishing = false; // set once "See results" is tapped

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  // Questions come from the database, filtered by the topic and
  // difficulty chosen on the previous screen.
  Future<void> _loadQuestions() async {
    try {
      final (questions, category) = await (
        QuestionRepository.questionsFor(widget.topic.id, widget.difficulty),
        QuestionRepository.category(widget.topic.categoryId),
      ).wait;
      if (mounted) {
        setState(() {
          _questions = questions;
          _category = category;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  List<Question> get _loaded => _questions!;
  Question get _current => _loaded[_index];
  bool get _answered => _selected != null;

  void _showResults() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultsScreen(
          topic: widget.topic,
          difficulty: widget.difficulty,
          correctCount: _correctCount,
          total: _loaded.length,
        ),
      ),
    );
  }

  void _select(int optionIndex) {
    if (_answered) return; // lock once answered
    setState(() {
      _selected = optionIndex;
      if (optionIndex == _current.correctIndex) _correctCount++;
    });
  }

  void _next() {
    if (_index == _loaded.length - 1) {
      if (_finishing) return; // ignore extra taps while an ad is opening
      _finishing = true;
      // The end of a quiz is the only place an interstitial may appear;
      // Results opens once it's closed, or straight away if none shows.
      AdService.instance.maybeShowInterstitial(onDone: _showResults);
      return;
    }
    setState(() {
      _index++;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loadFailed) {
      return const Scaffold(
        body: Center(child: Text("Couldn't load questions.")),
      );
    }
    final questions = _questions;
    final category = _category;
    if (questions == null || category == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.marigold)),
      );
    }
    if (questions.isEmpty) {
      return Scaffold(
        body: Center(
          child: Text('No questions yet for ${widget.topic.name} · ${widget.difficulty.label}'),
        ),
      );
    }

    final isCorrect = _selected == _current.correctIndex;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveCenter(
          maxWidth: 640,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _QuizHeader(index: _index, total: questions.length),
                const SizedBox(height: 28),
                _QuestionCard(
                  question: _current,
                  category: category,
                  eyebrow: '${widget.topic.name} · ${widget.difficulty.label}'.toUpperCase(),
                  // Once answered, the picture steps aside so the
                  // explanation fits without scrolling.
                  compact: _answered,
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < _current.options.length; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                    child: _OptionTile(
                      label: String.fromCharCode(65 + i),
                      text: _current.options[i],
                      state: !_answered
                          ? _OptionState.idle
                          : i == _current.correctIndex
                              ? _OptionState.correct
                              : i == _selected
                                  ? _OptionState.wrong
                                  : _OptionState.idle,
                      onTap: () => _select(i),
                    ),
                  ),
                // Explanation always shows once the question is answered,
                // whether the pick was right or wrong.
                if (_answered) ...[
                  const SizedBox(height: 14),
                  _ExplanationCard(isCorrect: isCorrect, explanation: _current.explanation),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _next,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: Text(_index == questions.length - 1 ? 'See results' : 'Next question'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Quit button, trail of progress dots, and an "n/total" counter.
class _QuizHeader extends StatelessWidget {
  final int index;
  final int total;

  const _QuizHeader({required this.index, required this.total});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Material(
            color: Colors.white,
            shape: CircleBorder(
              side: BorderSide(color: AppColors.ink.withValues(alpha: 0.14), width: 1.5),
            ),
            child: IconButton(
              tooltip: 'Quit quiz',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.close, size: 20, color: AppColors.ink),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: TrailProgress(total: total, currentIndex: index)),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40),
            child: Text(
              '${index + 1}/$total',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// The question in a card tinted with its category's colour. Shows the
/// question's own image when it has one, otherwise the category
/// illustration; both are hidden once [compact].
class _QuestionCard extends StatelessWidget {
  final Question question;
  final QuizCategory category;
  final String eyebrow;
  final bool compact;

  const _QuestionCard({
    required this.question,
    required this.category,
    required this.eyebrow,
    required this.compact,
  });

  static const _mediaHeight = 132.0;

  @override
  Widget build(BuildContext context) {
    final image = question.image;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: category.tint,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: category.deep,
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: _mediaHeight,
              width: double.infinity,
              child: image == null
                  ? _CategoryIllustration(category: category)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        'assets/questions/$image',
                        fit: BoxFit.cover,
                        // A missing file falls back to the illustration
                        // rather than an error box.
                        errorBuilder: (_, _, _) => _CategoryIllustration(category: category),
                      ),
                    ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            question.prompt,
            style: AppTextStyles.displaySerif.copyWith(
              color: AppColors.ink,
              fontSize: compact ? 18 : 20,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

/// The brand's dotted ring with the category icon in a solid circle.
class _CategoryIllustration extends StatelessWidget {
  final QuizCategory category;

  const _CategoryIllustration({required this.category});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 124,
        height: 124,
        child: Stack(
          alignment: Alignment.center,
          children: [
            TrailLogo(
              size: 124,
              ringColor: category.accent.withValues(alpha: 0.55),
              markColor: category.accent,
            ),
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(color: category.accent, shape: BoxShape.circle),
              child: Icon(category.icon, size: 30, color: category.onAccent),
            ),
          ],
        ),
      ),
    );
  }
}

enum _OptionState { idle, correct, wrong }

class _OptionTile extends StatelessWidget {
  final String label;
  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  const _OptionTile({
    required this.label,
    required this.text,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color border;
    final Color fill;
    final Color badgeColor;
    switch (state) {
      case _OptionState.correct:
        border = AppColors.moss;
        fill = Color.alphaBlend(AppColors.moss.withValues(alpha: 0.12), Colors.white);
        badgeColor = AppColors.moss;
        break;
      case _OptionState.wrong:
        border = AppColors.raspberry;
        fill = Color.alphaBlend(AppColors.raspberry.withValues(alpha: 0.12), Colors.white);
        badgeColor = AppColors.raspberry;
        break;
      case _OptionState.idle:
        border = AppColors.ink.withValues(alpha: 0.12);
        fill = Colors.white;
        badgeColor = Colors.transparent;
        break;
    }

    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: state == _OptionState.idle ? Colors.transparent : badgeColor,
                    border: Border.all(
                      color: state == _OptionState.idle ? AppColors.ink.withValues(alpha: 0.25) : badgeColor,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: state == _OptionState.idle ? AppColors.ink.withValues(alpha: 0.65) : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text, style: const TextStyle(fontSize: 15, height: 1.3, color: AppColors.ink)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExplanationCard extends StatelessWidget {
  final bool isCorrect;
  final String explanation;

  const _ExplanationCard({required this.isCorrect, required this.explanation});

  @override
  Widget build(BuildContext context) {
    final color = isCorrect ? AppColors.moss : AppColors.raspberry;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(10)),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(isCorrect ? Icons.check_circle_outline : Icons.info_outline, size: 15, color: color),
              const SizedBox(width: 6),
              Text(
                isCorrect ? 'Correct' : 'Not quite',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: color),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            explanation,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.ink.withValues(alpha: 0.72)),
          ),
        ],
      ),
    );
  }
}
