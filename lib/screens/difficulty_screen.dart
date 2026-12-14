import 'package:flutter/material.dart';
import '../data/question_repository.dart';
import '../models/question.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_center.dart';
import 'quiz_screen.dart';

class DifficultyScreen extends StatefulWidget {
  final Topic topic;

  const DifficultyScreen({super.key, required this.topic});

  @override
  State<DifficultyScreen> createState() => _DifficultyScreenState();
}

class _DifficultyScreenState extends State<DifficultyScreen> {
  late final Future<Map<Difficulty, int>> _counts =
      QuestionRepository.difficultyCounts(widget.topic.id);

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        title: Text('Choose a level',
            style: TextStyle(color: AppColors.ink.withValues(alpha: 0.55), fontSize: 13)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: ResponsiveCenter(
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(topic.name, style: AppTextStyles.displaySerif.copyWith(color: AppColors.ink, fontSize: 24)),
                const SizedBox(height: 28),
                SizedBox(
                  height: 260,
                  child: FutureBuilder(
                    future: _counts,
                    builder: (context, snapshot) {
                      final counts = snapshot.data;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: Difficulty.values.map((d) {
                          return Expanded(
                            child: _PeakCard(
                              difficulty: d,
                              topicId: topic.id,
                              topic: topic,
                              questionCount: counts?[d],
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PeakCard extends StatelessWidget {
  final Difficulty difficulty;
  final String topicId;
  final Topic topic;
  final int? questionCount; // null while the counts are still loading

  const _PeakCard({
    required this.difficulty,
    required this.topicId,
    required this.topic,
    required this.questionCount,
  });

  double get _height => switch (difficulty) {
        Difficulty.easy => 90.0,
        Difficulty.medium => 150.0,
        Difficulty.hard => 210.0,
      };

  @override
  Widget build(BuildContext context) {
    final enabled = (questionCount ?? 0) > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: enabled
            ? () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => QuizScreen(topic: topic, difficulty: difficulty),
                  ),
                )
            : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.35,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: _height,
                decoration: BoxDecoration(
                  color: difficulty.color,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                ),
              ),
              const SizedBox(height: 10),
              Text(difficulty.label,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.ink)),
              const SizedBox(height: 2),
              Text(questionCount == null ? '' : '$questionCount questions',
                  style: TextStyle(fontSize: 10, color: AppColors.ink.withValues(alpha: 0.5))),
            ],
          ),
        ),
      ),
    );
  }
}
