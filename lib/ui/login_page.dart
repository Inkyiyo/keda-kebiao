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
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Centered clean iOS-style Hero
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: ShapeDecoration(
                        color: colors.primary,
                        shape: AppShape.all(20),
                        shadows: [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: 0.28),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Center(
                        child: GlyphIcon(
                          KebiaoGlyphs.calendar,
                          color: colors.onPrimary,
                          size: 34,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '科大课表',
                    textAlign: TextAlign.center,
                    style: AppTextStyle.title1
                        .of(context, emphasized: true)
                        .copyWith(color: colors.onSurface),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '湖南科技大学统一身份认证 · 本地直连',
                    textAlign: TextAlign.center,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 28),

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

                  // Clean borderless inset grouped form card
                  Card(
                    radius: AppCorner.xl,
                    inert: true,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          child: TextField(
                            controller: _userCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              hintText: '学号',
                              border: NoInputBorder(),
                              enabledBorder: NoInputBorder(),
                              focusedBorder: NoInputBorder(),
                              filled: false,
                            ),
                          ),
                        ),
                        Container(
                          height: 0.5,
                          margin: const EdgeInsets.only(left: 16),
                          color: colors.outlineVariant.withValues(alpha: 0.45),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          child: TextField(
                            controller: _passCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              hintText: '统一认证密码',
                              border: NoInputBorder(),
                              enabledBorder: NoInputBorder(),
                              focusedBorder: NoInputBorder(),
                              filled: false,
                            ),
                            onSubmitted: (_) => _submit(),
                          ),
                        ),
                        Container(
                          height: 0.5,
                          margin: const EdgeInsets.only(left: 16),
                          color: colors.outlineVariant.withValues(alpha: 0.45),
                        ),
                        ListRow(
                          title: const Text('记住登录状态'),
                          trailing: Switch(
                            value: _remember,
                            onChanged: (v) => setState(() => _remember = v),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: state.loading ? null : _submit,
                      child: Text(state.loading ? '正在登录…' : '登录'),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Center(
                    child: TextButton(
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
                      child: const Text('先体验演示课表'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '仅直连学校教务服务器 · 校外请先连接校园 VPN',
                    textAlign: TextAlign.center,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant.withValues(alpha: 0.75)),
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
