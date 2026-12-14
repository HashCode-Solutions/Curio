import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum Difficulty { easy, medium, hard }

extension DifficultyLabel on Difficulty {
  String get label => switch (this) {
        Difficulty.easy => 'Easy',
        Difficulty.medium => 'Medium',
        Difficulty.hard => 'Hard',
      };

  Color get color => switch (this) {
        Difficulty.easy => AppColors.moss,
        Difficulty.medium => AppColors.marigold,
        Difficulty.hard => AppColors.raspberry,
      };
}

/// A group of topics (e.g. "Science & Nature"), and the colours its topic
/// cards use on Home. Rows of the database's `categories` table.
class QuizCategory {
  final String id;
  final String name;
  final Color accent; // featured card background, filter-chip dot
  final Color tint; // regular card background
  final Color deep; // small text on the tint

  const QuizCategory({
    required this.id,
    required this.name,
    required this.accent,
    required this.tint,
    required this.deep,
  });

  factory QuizCategory.fromRow(Map<String, Object?> row) => QuizCategory(
        id: row['id'] as String,
        name: row['name'] as String,
        accent: _hexColor(row['accent'] as String),
        tint: _hexColor(row['tint'] as String),
        deep: _hexColor(row['deep'] as String),
      );

  /// Text colour that reads on [accent]: white on the dark accents,
  /// ink on light ones like marigold.
  Color get onAccent =>
      ThemeData.estimateBrightnessForColor(accent) == Brightness.dark ? Colors.white : AppColors.ink;

  /// Icon for the quiz screen's illustration, shown when a question has no
  /// image of its own. Add an entry when you add a category.
  IconData get icon => _categoryIcons[id] ?? Icons.lightbulb_outline;

  static const _categoryIcons = <String, IconData>{
    'science_nature': Icons.science_outlined,
    'world_past': Icons.public_outlined,
    'tech_digital': Icons.developer_board_outlined,
    'arts_culture': Icons.palette_outlined,
  };

  /// "#RRGGBB" → an opaque [Color].
  static Color _hexColor(String hex) =>
      Color(0xFF000000 | int.parse(hex.replaceFirst('#', ''), radix: 16));
}

class Topic {
  final String id;
  final String categoryId;
  final String name;

  const Topic({
    required this.id,
    required this.categoryId,
    required this.name,
  });

  factory Topic.fromRow(Map<String, Object?> row) => Topic(
        id: row['id'] as String,
        categoryId: row['category_id'] as String,
        name: row['name'] as String,
      );
}

/// A single quiz question. [correctIndex] points into [options].
/// [explanation] is shown after the user answers, right or wrong —
/// this is what makes the "why" panel on the quiz screen possible.
class Question {
  final String topicId;
  final Difficulty difficulty;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String? image; // optional file name under assets/questions/

  const Question({
    required this.topicId,
    required this.difficulty,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.image,
  });

  factory Question.fromRow(Map<String, Object?> row) => Question(
        topicId: row['topic_id'] as String,
        difficulty: Difficulty.values.byName(row['difficulty'] as String),
        prompt: row['prompt'] as String,
        options: (jsonDecode(row['options'] as String) as List).cast<String>(),
        correctIndex: row['correct_index'] as int,
        explanation: row['explanation'] as String,
        image: row['image'] as String?,
      );
}
