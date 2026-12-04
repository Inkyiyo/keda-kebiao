import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/schedule_engine.dart';
import '../providers/app_provider.dart';
import 'glyphs.dart';
import 'widgets.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _checkingUpdate = false;

  Future<void> _handleCheckUpdate() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final notifier = ref.read(appProvider.notifier);
      final res = await notifier.checkUpdate();
      final opened = await notifier.openUrl(res.targetUrl);
      if (mounted) {
        BannerHost.maybeOf(context)?.show(
          opened ? res.message : '无法打开浏览器，请手动访问 ${res.targetUrl}',
          level: res.hasUpdate ? BannerLevel.success : BannerLevel.info,
        );
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final notifier = ref.read(appProvider.notifier);
    final colors = context.colorScheme;
    final appearance = state.appearance;
    final isDemo = state.demo;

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
                    '${state.campus.label}${isDemo ? " · 演示模式" : ""} · 第 ${state.currentWeek}/${state.activeTerm.totalWeeks} 周',
                  ),
                  trailing: OutlinedButton(
                    onPressed: () => notifier.logout(),
                    child: const Text('退出'),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Appearance (System theme + Monochrome default, Azure locked, Liquid Glass always ON)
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
                        (ColorStyle.monochrome, '纯净'),
                        (ColorStyle.vivid, '鲜明'),
                        (ColorStyle.tinted, '浸润'),
                        (ColorStyle.soft, '柔和'),
                      ],
                      value: appearance.colorStyle,
                      onChanged: (s) =>
                          notifier.updateAppearance(appearance.copyWith(colorStyle: s)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Reminders & Native Alarms (OFF by default, force disabled in demo mode)
              InfoHeader(
                info: const Info(label: '上课提醒与闹钟', glyph: KebiaoGlyphs.bell),
                actions: [
                  if (!isDemo)
                    TextButton(
                      onPressed: () async {
                        final msg = await notifier.testSystemAlarm();
                        if (context.mounted) {
                          BannerHost.maybeOf(context)?.show(
                            msg,
                            level: BannerLevel.info,
                          );
                        }
                      },
                      child: const Text('测试闹钟'),
                    ),
                  if (!isDemo)
                    TextButton(
                      onPressed: () async {
                        await notifier.sendTestNotification(isWake: false);
                        if (context.mounted) {
                          BannerHost.maybeOf(context)?.show(
                            '已发送测试通知，请查看状态栏',
                            level: BannerLevel.info,
                          );
                        }
                      },
                      child: const Text('测试提醒'),
                    ),
                ],
              ),
              Card(
                radius: AppCorner.xl,
                inert: true,
                child: Column(
                  children: [
                    ListRow(
                      title: const Text('早课叫醒闹钟'),
                      subtitle: Text(
                        isDemo
                            ? '演示账号下强制关闭，登录真实账号后可开启'
                            : (state.reminders.wakeEnabled
                                ? (state.nextWakeDesc.isNotEmpty
                                    ? '下次：${state.nextWakeDesc}'
                                    : '已开启 · 上午首节课前 ${state.reminders.wakeLeadMinutes} 分钟')
                                : '默认关闭 · 点击手动开启'),
                      ),
                      trailing: Switch(
                        value: !isDemo && state.reminders.wakeEnabled,
                        onChanged: isDemo
                            ? null
                            : (v) async {
                                await notifier.updateReminders(
                                  state.reminders.copyWith(wakeEnabled: v),
                                );
                                if (context.mounted) {
                                  BannerHost.maybeOf(context)?.show(
                                    v ? '已开启早课叫醒闹钟' : '已关闭早课叫醒闹钟',
                                    level: BannerLevel.info,
                                  );
                                }
                              },
                      ),
                    ),
                    ListRow(
                      title: const Text('课前提醒通知'),
                      subtitle: Text(
                        isDemo
                            ? '演示账号下强制关闭，登录真实账号后可开启'
                            : (state.reminders.remindEnabled
                                ? (state.nextRemindDesc.isNotEmpty
                                    ? '下次：${state.nextRemindDesc}'
                                    : '已开启 · 课前 ${state.reminders.remindLeadMinutes} 分钟推送')
                                : '默认关闭 · 点击手动开启'),
                      ),
                      trailing: Switch(
                        value: !isDemo && state.reminders.remindEnabled,
                        onChanged: isDemo
                            ? null
                            : (v) async {
                                await notifier.updateReminders(
                                  state.reminders.copyWith(remindEnabled: v),
                                );
                                if (context.mounted) {
                                  BannerHost.maybeOf(context)?.show(
                                    v ? '已开启课前提醒通知' : '已关闭课前提醒通知',
                                    level: BannerLevel.info,
                                  );
                                }
                              },
                      ),
                    ),
                    if (!isDemo && state.reminders.remindEnabled)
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

              // Multi-Term Manager
              InfoHeader(
                info: const Info(label: '多学期管理', glyph: KebiaoGlyphs.calendar),
                actions: [
                  TextButton(
                    onPressed: () => _openAddTermSheet(context),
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

              // About, Repo URL, Update Checker & Diagnostics
              const InfoHeader(info: Info(label: '关于与更新', glyph: KebiaoGlyphs.sparkles)),
              Card(
                radius: AppCorner.xl,
                inert: true,
                child: Column(
                  children: [
                    Card(
                      fill: Colors.transparent,
                      onPressed: () async {
                        final ok = await notifier.openUrl(kRepoUrl);
                        if (!ok && context.mounted) {
                          BannerHost.maybeOf(context)?.show(
                            '无法打开浏览器，请手动访问 $kRepoUrl',
                            level: BannerLevel.info,
                          );
                        }
                      },
                      child: ListRow(
                        title: const Text('项目地址'),
                        subtitle: Text(
                          'github.com/Inkyiyo/keda-kebiao',
                          style: AppTextStyle.caption1
                              .of(bodyCtx)
                              .copyWith(color: colors.primary),
                        ),
                        trailing: const GlyphIcon(Glyphs.chevronForward, size: 18),
                      ),
                    ),
                    Card(
                      fill: Colors.transparent,
                      onPressed: _checkingUpdate ? null : _handleCheckUpdate,
                      child: ListRow(
                        title: const Text('检查更新'),
                        subtitle: Text(
                          _checkingUpdate ? '正在检查 GitHub Release…' : '当前版本 v$kAppVersion',
                        ),
                        trailing: Text(
                          _checkingUpdate ? '检查中' : '检测',
                          style: AppTextStyle.caption1
                              .of(bodyCtx, emphasized: true)
                              .copyWith(color: colors.primary),
                        ),
                      ),
                    ),
                    Card(
                      fill: Colors.transparent,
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
            ],
          ),
        ),
      ),
    );
  }

  void _openAddTermSheet(BuildContext context) {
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
