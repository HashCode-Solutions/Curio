import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';
import '../ads/ad_service.dart';
import '../data/question_repository.dart';
import '../models/question.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../widgets/responsive_center.dart';
import '../widgets/banner_ad_slot.dart';
import '../widgets/trail_logo.dart';
import 'difficulty_screen.dart';

/// Home: a "bento" grid of topics, filtered by category chips and a
/// search field. The first topic in view gets a large featured card in
/// its category's accent colour; topics with no questions yet show as
/// "Soon" and can't be opened.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Future<_HomeData> _load = _HomeData.load();
  String? _categoryId; // null = All
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const BannerAdSlot(),
      body: SafeArea(
        child: FutureBuilder(
          future: _load,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  "Couldn't load topics.",
                  style: TextStyle(color: AppColors.ink.withValues(alpha: 0.55), fontSize: 13),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator(color: AppColors.marigold));
            }
            return _buildContent(snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _buildContent(_HomeData data) {
    final shown = data.visibleTopics(categoryId: _categoryId, query: _query);

    return ResponsiveCenter(
      maxWidth: 960,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = gridColumnsFor(constraints.maxWidth);
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                sliver: SliverToBoxAdapter(child: _Header(data: data)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: _SearchField(onChanged: (q) => setState(() => _query = q)),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: _CategoryChips(
                    categories: data.categories,
                    selectedId: _categoryId,
                    onSelected: (id) => setState(() => _categoryId = id),
                  ),
                ),
              ),
              if (shown.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 40, 20, 20),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'No topics match "${_query.trim()}".',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.ink.withValues(alpha: 0.55), fontSize: 13),
                    ),
                  ),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: _TopicCard(
                      topic: shown.first,
                      category: data.categoryOf(shown.first),
                      count: data.countOf(shown.first),
                      featured: true,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  sliver: SliverGrid.builder(
                    itemCount: shown.length - 1,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: 156,
                    ),
                    itemBuilder: (context, i) {
                      final topic = shown[i + 1];
                      return _TopicCard(
                        topic: topic,
                        category: data.categoryOf(topic),
                        count: data.countOf(topic),
                      );
                    },
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Everything Home shows, loaded in one go.
class _HomeData {
  final List<QuizCategory> categories;
  final List<Topic> topics;
  final Map<String, int> counts;
  final Map<String, QuizCategory> _categoriesById;

  _HomeData(this.categories, this.topics, this.counts)
      : _categoriesById = {for (final c in categories) c.id: c};

  static Future<_HomeData> load() async {
    final (categories, topics, counts) = await (
      QuestionRepository.categories(),
      QuestionRepository.topics(),
      QuestionRepository.questionCountsByTopic(),
    ).wait;
    return _HomeData(categories, topics, counts);
  }

  QuizCategory categoryOf(Topic topic) => _categoriesById[topic.categoryId]!;
  int countOf(Topic topic) => counts[topic.id] ?? 0;

  /// Topics in the selected category (all when null) whose name contains
  /// [query]. Playable topics come first so the featured card is never a
  /// "Soon" one while anything playable is in view.
  List<Topic> visibleTopics({String? categoryId, String query = ''}) {
    final q = query.trim().toLowerCase();
    final matches = topics
        .where((t) => categoryId == null || t.categoryId == categoryId)
        .where((t) => q.isEmpty || t.name.toLowerCase().contains(q))
        .toList();
    return [
      ...matches.where((t) => countOf(t) > 0),
      ...matches.where((t) => countOf(t) == 0),
    ];
  }
}

class _Header extends StatelessWidget {
  final _HomeData data;

  const _Header({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pick a trail.',
          style: AppTextStyles.displaySerifItalic.copyWith(color: AppColors.ink, fontSize: 34, height: 1.05),
        ),
        const SizedBox(height: 4),
        Text(
          '${data.topics.length} topics across ${data.categories.length} categories',
          style: TextStyle(color: AppColors.ink.withValues(alpha: 0.6), fontSize: 13),
        ),
        // Only shown where privacy rules (e.g. GDPR) require a way to
        // change the ad-consent choice later.
        ValueListenableBuilder(
          valueListenable: AdService.instance.privacyOptionsRequired,
          builder: (context, needed, _) {
            if (!needed) return const SizedBox.shrink();
            return TextButton(
              onPressed: AdService.instance.showPrivacyOptions,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: AppColors.ink.withValues(alpha: 0.6),
              ),
              child: const Text('Privacy settings', style: TextStyle(fontSize: 13)),
            );
          },
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const _SearchField({required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppColors.ink.withValues(alpha: 0.1), width: 1.5),
    );
    return TextField(
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 15, color: AppColors.ink),
      decoration: InputDecoration(
        hintText: 'Search topics',
        hintStyle: TextStyle(color: AppColors.ink.withValues(alpha: 0.45)),
        prefixIcon: Icon(Icons.search, color: AppColors.ink.withValues(alpha: 0.55)),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.ink, width: 1.5)),
      ),
    );
  }
}

class _CategoryChips extends StatelessWidget {
  final List<QuizCategory> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  const _CategoryChips({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _Chip(
            label: 'All',
            dotColor: selectedId == null ? AppColors.marigold : AppColors.ink,
            selected: selectedId == null,
            onTap: () => onSelected(null),
          ),
          for (final c in categories)
            _Chip(
              label: c.name,
              dotColor: c.accent,
              selected: selectedId == c.id,
              onTap: () => onSelected(c.id),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color dotColor;
  final bool selected;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.dotColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shape = StadiumBorder(
      side: BorderSide(color: selected ? AppColors.ink : AppColors.ink.withValues(alpha: 0.14), width: 1.5),
    );
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AppColors.ink : Colors.white,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: selected ? AppColors.paper : AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  final Topic topic;
  final QuizCategory category;
  final int count;
  final bool featured;

  const _TopicCard({
    required this.topic,
    required this.category,
    required this.count,
    this.featured = false,
  });

  @override
  Widget build(BuildContext context) {
    final playable = count > 0;
    final onAccent = category.onAccent;
    final onAccentIsWhite = onAccent == Colors.white;

    final background = featured ? category.accent : category.tint;
    final foreground = featured ? onAccent : AppColors.ink;
    final subtle = featured ? onAccent.withValues(alpha: onAccentIsWhite ? 0.85 : 0.75) : category.deep;
    final ring = featured ? onAccent.withValues(alpha: onAccentIsWhite ? 0.55 : 0.45) : category.accent;
    final ringSize = featured ? 150.0 : 96.0;
    final ringOffset = featured ? -30.0 : -26.0;

    return SizedBox(
      height: featured ? 176 : 156,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: playable
              ? () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => DifficultyScreen(topic: topic)),
                  )
              : null,
          child: Stack(
            children: [
              // The brand's dotted ring, cropped off the top-right corner.
              Positioned(
                right: ringOffset,
                top: ringOffset,
                child: TrailLogo(size: ringSize, ringColor: ring, markColor: ring),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: subtle,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      topic.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.displaySerif.copyWith(
                        color: foreground,
                        fontSize: featured ? 30 : 21,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (playable)
                      Text(
                        '$count questions · Easy to Hard',
                        style: TextStyle(fontSize: 12, color: subtle),
                      )
                    else
                      _SoonTag(color: subtle),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small dashed-outline "Soon" pill for topics with no questions yet.
class _SoonTag extends StatelessWidget {
  final Color color;

  const _SoonTag({required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedPillPainter(color: color.withValues(alpha: 0.6)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        child: Text(
          'Soon',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
        ),
      ),
    );
  }
}

class _DashedPillPainter extends CustomPainter {
  final Color color;

  _DashedPillPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final pill = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(size.height / 2),
      ));
    const dash = 3.0, gap = 2.5;
    for (final PathMetric metric in pill.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPillPainter oldDelegate) => oldDelegate.color != color;
}
