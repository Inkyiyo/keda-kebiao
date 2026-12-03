import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(appProvider.notifier).prefetchAllWeeks();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final notifier = ref.read(appProvider.notifier);
    final colors = context.colorScheme;
    final totalWeeks = state.activeTerm.totalWeeks;
    final all = notifier.computeCourseStats();
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all
            .where((c) =>
                c.name.toLowerCase().contains(q) ||
                c.teachers.any((t) => t.toLowerCase().contains(q)) ||
                c.slots.any((s) => s.toLowerCase().contains(q)))
            .toList();

    return PrismScaffold(
      bar: prismBar(
        title: Text('全学期课程（${filtered.length}）'),
        actions: [
          TextButton(
            onPressed: state.scanning
                ? null
                : () => notifier.prefetchAllWeeks(force: true),
            child: Text(state.scanning ? '${state.scannedWeeks}/$totalWeeks周' : '并发校对'),
          ),
        ],
      ),
      // Pin search bar + scan progress cleanly below AppBar via headerBuilder
      headerBuilder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Column(
          children: [
            Card(
              radius: AppCorner.xl,
              inert: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    hintText: '搜索课程名、教师或教室…',
                    border: NoInputBorder(),
                    enabledBorder: NoInputBorder(),
                    focusedBorder: NoInputBorder(),
                    filled: false,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
            ),
            if (state.scanning) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: totalWeeks > 0 ? (state.scannedWeeks / totalWeeks).clamp(0.0, 1.0) : null,
              ),
            ],
          ],
        ),
      ),
      body: filtered.isEmpty
          ? Center(
              child: Text(
                state.scanning ? '正在并发拉取全学期课表…' : '暂无匹配的课程',
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: colors.onSurfaceVariant),
              ),
            )
          : ListView.separated(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                BottomInsetScope.of(context) + 28,
              ),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (ctx, idx) {
                final c = filtered[idx];
                final teacherText = c.teachers.isEmpty
                    ? '教师未填'
                    : (c.teachers.length <= 3
                        ? c.teachers.join('、')
                        : '${c.teachers.take(2).join("、")} 等 ${c.teachers.length} 位');
                final datesPreview = c.remainingDates.isEmpty
                    ? '已结课'
                    : '剩余上课：${c.remainingDates.take(6).join("、")}'
                        '${c.remainingDates.length > 6 ? " 等 ${c.remainingDates.length} 次" : ""}';

                return Card(
                  radius: AppCorner.xl,
                  padding: const EdgeInsets.all(14),
                  inert: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GlyphIcon(
                            c.isCustom ? KebiaoGlyphs.sparkles : KebiaoGlyphs.book,
                            size: 18,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              c.name,
                              style: AppTextStyle.headline
                                  .of(ctx, emphasized: true)
                                  .copyWith(color: colors.onSurface),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: ShapeDecoration(
                              color: colors.primary.withValues(alpha: 0.12),
                              shape: AppShape.full,
                            ),
                            child: Text(
                              '${c.weekCount} 周',
                              style: AppTextStyle.caption2
                                  .of(ctx, emphasized: true)
                                  .copyWith(color: colors.primary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        teacherText,
                        style: AppTextStyle.caption1
                            .of(ctx)
                            .copyWith(color: colors.onSurfaceVariant),
                      ),
                      if (c.slots.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          c.slots.join('\n'),
                          style: AppTextStyle.caption1
                              .of(ctx)
                              .copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '共 ${c.totalSections} 节 · 已上 ${c.doneSections} 节 · 还剩 ${c.remainingSections} 节',
                            style: AppTextStyle.caption2
                                .of(ctx, emphasized: true)
                                .copyWith(color: colors.onSurface),
                          ),
                          Text(
                            '${(c.progress * 100).round()}%',
                            style: AppTextStyle.caption2
                                .of(ctx)
                                .copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      LinearProgressIndicator(value: c.progress),
                      const SizedBox(height: 7),
                      Text(
                        datesPreview,
                        style: AppTextStyle.caption2.of(ctx).copyWith(
                              color: c.remainingDates.isEmpty
                                  ? colors.onSurfaceVariant
                                  : colors.primary,
                            ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
