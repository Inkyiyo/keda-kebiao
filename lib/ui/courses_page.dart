import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../models/models.dart';
import '../providers/app_provider.dart';
import 'glyphs.dart';
import 'widgets.dart';

class CoursesPage extends ConsumerStatefulWidget {
  const CoursesPage({super.key});

  @override
  ConsumerState<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends ConsumerState<CoursesPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(appProvider.notifier);
    // Watch state so UI refreshes when term/overlays change
    ref.watch(appProvider);
    final all = notifier.scanTermCourses();
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all
            .where((c) =>
                c.name.toLowerCase().contains(q) ||
                c.teacher.toLowerCase().contains(q) ||
                c.location.toLowerCase().contains(q))
            .toList();

    return PrismScaffold(
      bar: prismBar(title: Text('全学期课程（${filtered.length}）')),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            const SizedBox(height: 6),
            TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: '搜索课程名、教师或教室…',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        '暂无匹配的课程',
                        style: AppTextStyle.subheadline
                            .of(context)
                            .copyWith(color: context.colorScheme.onSurfaceVariant),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.only(bottom: BottomInsetScope.of(context) + 28),
                      children: [
                        Card(
                          radius: AppCorner.xl,
                          inert: true,
                          child: Column(
                            children: [
                              for (final c in filtered)
                                ListRow(
                                  leading: GlyphIcon(
                                    c.source == CourseSource.custom
                                        ? KebiaoGlyphs.sparkles
                                        : KebiaoGlyphs.book,
                                    size: 20,
                                  ),
                                  title: Text(c.name),
                                  subtitle: Text(
                                    '${c.teacher.isEmpty ? "未知教师" : c.teacher} · '
                                    '${c.location.isEmpty ? "未知教室" : c.location} · '
                                    '周${weekdayLabels[c.weekday - 1]} 第${c.start}–${c.end}节',
                                  ),
                                  trailing: Text(c.weeks.isEmpty ? '' : '${c.weeks}周'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
