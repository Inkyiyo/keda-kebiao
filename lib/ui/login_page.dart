import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../models/models.dart';
import '../providers/app_provider.dart';
import 'glyphs.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  CampusKey _campus = CampusKey.main;
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _remember = true;

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final err = await ref.read(appProvider.notifier).login(
          username: _userCtrl.text,
          password: _passCtrl.text,
          campus: _campus,
        );
    if (err != null && mounted) {
      BannerHost.maybeOf(context)?.show(err, level: BannerLevel.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final colors = context.colorScheme;

    return Surface(
      color: SurfaceLevel.page.colorOf(colors),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Brand header
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: ShapeDecoration(
                        color: colors.primary,
                        shape: AppShape.all(16),
                      ),
                      child: Center(
                        child: GlyphIcon(
                          KebiaoGlyphs.calendar,
                          color: colors.onPrimary,
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '科大课表',
                            style: AppTextStyle.title2
                                .of(context, emphasized: true)
                                .copyWith(color: colors.onSurface),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '湖南科技大学移动教务 · Prism UI',
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Campus switcher
                SegmentedControl<CampusKey>(
                  segments: const [
                    (CampusKey.main, '本部校区'),
                    (CampusKey.xx, '潇湘学院'),
                  ],
                  value: _campus,
                  onChanged: (v) => setState(() => _campus = v),
                ),
                const SizedBox(height: 16),

                // Credentials card
                Card(
                  radius: AppCorner.xl,
                  padding: const EdgeInsets.all(16),
                  inert: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _userCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: '学号（统一身份认证学号）',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          hintText: '密码（统一身份认证密码）',
                        ),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 8),
                      ListRow(
                        padding: EdgeInsets.zero,
                        title: const Text('记住登录态'),
                        subtitle: const Text('仅保存在本机，不经过任何第三方服务器'),
                        trailing: Switch(
                          value: _remember,
                          onChanged: (v) => setState(() => _remember = v),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                FilledButton(
                  onPressed: state.loading ? null : _submit,
                  child: Text(state.loading ? '正在连接统一认证…' : '登录教务系统'),
                ),
                const SizedBox(height: 12),

                OutlinedButton.icon(
                  onPressed: state.loading
                      ? null
                      : () async {
                          await ref.read(appProvider.notifier).enterDemo();
                          if (context.mounted) {
                            BannerHost.maybeOf(context)?.show(
                              '已进入演示课表模式',
                              level: BannerLevel.success,
                            );
                          }
                        },
                  icon: const GlyphIcon(KebiaoGlyphs.sparkles, size: 18),
                  label: const Text('先体验演示课表'),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    '仅直连学校教务服务器 · 校外请先连校园 VPN',
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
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
