import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/schedule_engine.dart';
import '../providers/app_provider.dart';
import 'glyphs.dart';
import 'widgets.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    final notifier = ref.read(appProvider.notifier);
    final colors = context.colorScheme;
    final appearance = state.appearance;

    return PrismScaffold(
      bar: prismBar(title: const Text('我的')),
      body: Builder(
        builder: (bodyCtx) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(bodyCtx).top + 8,
            16,
            BottomInsetScope.of(bodyCtx) + 32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Account
              Card(
                radius: AppCorner.xl,
                inert: true,
                child: ListRow(
                  title: Text(state.username.isEmpty ? '未登录' : state.username),
                  subtitle: Text(
                    '${state.campus.label}${state.demo ? " · 演示模式" : ""} · 第 ${state.currentWeek}/${state.activeTerm.totalWeeks} 周',
                  ),
                  trailing: OutlinedButton(
                    onPressed: () => notifier.logout(),
                    child: const Text('退出'),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Clean Prism UI Appearance (Azure locked, Liquid Glass always ON)
              const InfoHeader(info: Info(label: '外观', glyph: KebiaoGlyphs.sun)),
              Card(
                radius: AppCorner.xl,
                padding: const EdgeInsets.all(14),
                inert: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedControl<ThemeMode>(
                      segments: const [
                        (ThemeMode.system, '跟随系统'),
                        (ThemeMode.light, '浅色'),
                        (ThemeMode.dark, '深色'),
                      ],
                      value: appearance.themeMode,
                      onChanged: (m) =>
                          notifier.updateAppearance(appearance.copyWith(themeMode: m)),
                    ),
                    const SizedBox(height: 12),
                    SegmentedControl<ColorStyle>(
                      segments: const [
                        (ColorStyle.vivid, '鲜明'),
                        (ColorStyle.tinted, '浸润'),
                        (ColorStyle.soft, '柔和'),
                        (ColorStyle.monochrome, '纯净'),
                      ],
                      value: appearance.colorStyle,
                      onChanged: (s) =>
                          notifier.updateAppearance(appearance.copyWith(colorStyle: s)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Multi-Term Manager
              InfoHeader(
                info: const Info(label: '多学期管理', glyph: KebiaoGlyphs.calendar),
                actions: [
                  TextButton(
                    onPressed: () => _openAddTermSheet(context, ref),
                    child: const Text('新建学期'),
                  ),
                ],
              ),
              Card(
                radius: AppCorner.xl,
                inert: true,
                child: Column(
                  children: [
                    for (final term in state.terms)
                      ListRow(
                        title: Text(
                          term.id == state.activeTermId ? '${term.name}（当前）' : term.name,
                        ),
                        subtitle: Text('开学周一：${term.termStart} · 共 ${term.totalWeeks} 周'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (term.id != state.activeTermId)
                              TextButton(
                                onPressed: () => notifier.switchTerm(term.id),
                                child: const Text('切换'),
                              ),
                            if (state.terms.length > 1)
                              IconButton(
                                onPressed: () => notifier.deleteTerm(term.id),
                                icon: const GlyphIcon(KebiaoGlyphs.trash, size: 18),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Reminders
              const InfoHeader(info: Info(label: '上课提醒与闹钟', glyph: KebiaoGlyphs.bell)),
              Card(
                radius: AppCorner.xl,
                inert: true,
                child: Column(
                  children: [
                    ListRow(
                      title: const Text('早课叫醒闹钟'),
                      subtitle: Text('上午第一节课前 ${state.reminders.wakeLeadMinutes} 分钟'),
                      trailing: Switch(
                        value: state.reminders.wakeEnabled,
                        onChanged: (v) =>
                            notifier.updateReminders(state.reminders.copyWith(wakeEnabled: v)),
                      ),
                    ),
                    ListRow(
                      title: const Text('课前提醒通知'),
                      subtitle: Text('提前 ${state.reminders.remindLeadMinutes} 分钟推送'),
                      trailing: Switch(
                        value: state.reminders.remindEnabled,
                        onChanged: (v) =>
                            notifier.updateReminders(state.reminders.copyWith(remindEnabled: v)),
                      ),
                    ),
                    ListRow(
                      title: const Text('每节课前都提醒'),
                      subtitle: const Text('关闭时仅提醒下午第一节课'),
                      trailing: Switch(
                        value: state.reminders.remindAllClasses,
                        onChanged: (v) => notifier.updateReminders(
                          state.reminders.copyWith(remindAllClasses: v),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Diagnostics
              Card(
                radius: AppCorner.xl,
                onPressed: () {
                  final logText = notifier.diag.format();
                  Clipboard.setData(ClipboardData(text: logText));
                  BannerHost.maybeOf(context)?.show(
                    '脱敏诊断日志已复制到剪贴板',
                    level: BannerLevel.info,
                  );
                },
                child: ListRow(
                  title: const Text('复制脱敏诊断日志'),
                  subtitle: Text(
                    '密码、token 与学号后 6 位自动打码',
                    style: AppTextStyle.caption1
                        .of(bodyCtx)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
                  trailing: const GlyphIcon(Glyphs.chevronForward, size: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAddTermSheet(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController(text: '2026-2027 第二学期');
    final startCtrl = TextEditingController(text: getDemoTermStart());

    showFormSheet<void>(
      context: context,
      builder: (sheetCtx) => PrismScaffold(
        bar: prismBar(
          title: const Text('新建学期'),
          actions: [
            IconButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              icon: const GlyphIcon(Glyphs.close, size: 18),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                radius: AppCorner.xl,
                padding: const EdgeInsets.all(14),
                inert: true,
                child: Column(
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(hintText: '学期名称（如 2026-2027 第二学期）'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: startCtrl,
                      decoration: const InputDecoration(
                        hintText: '第一周周一日期（YYYY-MM-DD）',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  await ref
                      .read(appProvider.notifier)
                      .addTerm(nameCtrl.text.trim(), startCtrl.text.trim(), 20);
                  if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                  if (context.mounted) {
                    BannerHost.maybeOf(context)?.show('已创建并切换学期', level: BannerLevel.success);
                  }
                },
                child: const Text('创建并切换'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
