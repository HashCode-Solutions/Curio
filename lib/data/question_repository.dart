import '../models/question.dart';
import 'app_database.dart';

/// Everything the screens read about categories, topics and questions.
/// Backed by the bundled SQLite database for now; swapping in Firestore
/// later only means reimplementing these methods — the screens just
/// await them.
class QuestionRepository {
  QuestionRepository._();

  static Future<List<QuizCategory>> categories() async {
    final db = await AppDatabase.instance;
    final rows = await db.query('categories', orderBy: 'sort_order, name');
    return rows.map(QuizCategory.fromRow).toList();
  }

  static Future<QuizCategory> category(String id) async {
    final db = await AppDatabase.instance;
    final rows = await db.query('categories', where: 'id = ?', whereArgs: [id], limit: 1);
    return QuizCategory.fromRow(rows.single);
  }

  /// All topics, grouped in category order.
  static Future<List<Topic>> topics() async {
    final db = await AppDatabase.instance;
    final rows = await db.rawQuery(
      'SELECT t.* FROM topics t JOIN categories c ON c.id = t.category_id '
      'ORDER BY c.sort_order, c.name, t.sort_order, t.name',
    );
    return rows.map(Topic.fromRow).toList();
  }

  /// Number of questions per topic id, across all difficulties.
  static Future<Map<String, int>> questionCountsByTopic() async {
    final db = await AppDatabase.instance;
    final rows = await db.rawQuery(
      'SELECT topic_id, COUNT(*) AS n FROM questions GROUP BY topic_id',
    );
    return {for (final r in rows) r['topic_id'] as String: r['n'] as int};
  }

  /// Number of questions at each difficulty for one topic. Difficulties
  /// with no questions are present with a count of 0.
  static Future<Map<Difficulty, int>> difficultyCounts(String topicId) async {
    final db = await AppDatabase.instance;
    final rows = await db.rawQuery(
      'SELECT difficulty, COUNT(*) AS n FROM questions WHERE topic_id = ? GROUP BY difficulty',
      [topicId],
    );
    final counts = {for (final d in Difficulty.values) d: 0};
    for (final r in rows) {
      counts[Difficulty.values.byName(r['difficulty'] as String)] = r['n'] as int;
    }
    return counts;
  }

  /// The questions for one topic and difficulty, in a fresh random order.
  static Future<List<Question>> questionsFor(String topicId, Difficulty difficulty) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'questions',
      where: 'topic_id = ? AND difficulty = ?',
      whereArgs: [topicId, difficulty.name],
    );
    return rows.map(Question.fromRow).toList()..shuffle();
  }
}
