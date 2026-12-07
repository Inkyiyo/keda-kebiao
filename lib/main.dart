import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'core/diag.dart';
import 'providers/app_provider.dart';
import 'ui/courses_page.dart';
import 'ui/glyphs.dart';
import 'ui/l10n.dart';
import 'ui/login_page.dart';
import 'ui/settings_page.dart';
import 'ui/timetable_page.dart';
import 'ui/today_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Record framework/render errors into the diagnostic log so they can be
  // exported later instead of vanishing with the error screen.
  final defaultOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    DiagLogger.shared.record('E', '框架异常：${details.exceptionAsString()}');
    final frames = details.stack?.toString().split('\n').take(8).join('\n');
    if (frames != null && frames.isNotEmpty) {
      DiagLogger.shared.record('E', frames);
    }
    defaultOnError?.call(details);
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    DiagLogger.shared.record('E', '未捕获异常：$error');
    return false;
  };
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: const Color(0xFFF2F2F7),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Text(
          '界面渲染异常：${details.exceptionAsString()}',
          style: const TextStyle(color: Color(0xFF1C1C1E), fontSize: 13),
        ),
      ),
    );
  };
  runApp(const ProviderScope(child: KebiaoApp()));
}

class KebiaoApp extends ConsumerWidget {
  const KebiaoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appProvider.select((s) => s.appearance));

    return PrismApp(
      title: '科大课表',
      themeMode: appearance.themeMode,
      // Liquid Glass permanently enabled, seed color locked to Azure
      liquidGlass: LiquidGlassQuality.standard,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAzureSeed,
          brightness: Brightness.light,
          style: appearance.colorStyle,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAzureSeed,
          brightness: Brightness.dark,
          style: appearance.colorStyle,
        ),
      ),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const [
        KebiaoUiLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        if (size.isEmpty) {
          return const SizedBox.shrink();
        }
        return ViewScope(
          size: size,
          isMobile: size.width < 720,
          child: child!,
        );
      },
      home: const _RootShell(),
    );
  }
}

class _RootShell extends ConsumerStatefulWidget {
  const _RootShell();

  @override
  ConsumerState<_RootShell> createState() => _RootShellState();
}

class _RootShellState extends ConsumerState<_RootShell> {
  int _tab = 0;
  bool _sidebarExpanded = true;

  static const _pages = <Widget>[
    TimetablePage(),
    TodayPage(),
    CoursesPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    if (!state.initialized) {
      return Surface(
        color: SurfaceLevel.page.colorOf(context.colorScheme),
        child: const Center(child: ActivityIndicator.page()),
      );
    }
    if (!state.loggedIn) {
      return const LoginPage();
    }

    final isMobile = ViewScope.isMobileOf(context);
    if (isMobile) {
      final dockInset = NavigationDock.insetOf(context);
      return Surface(
        color: SurfaceLevel.page.colorOf(context.colorScheme),
        child: Stack(
          fit: StackFit.expand,
          children: [
            BottomInsetScope(
              inset: dockInset,
              child: IndexedStack(index: _tab, children: _pages),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: NavigationDock(
                selectedIndex: _tab,
                onSelected: (i) => setState(() => _tab = i),
                destinations: const [
                  NavigationDockDestination(glyph: KebiaoGlyphs.calendar, label: '课表'),
                  NavigationDockDestination(glyph: KebiaoGlyphs.clock, label: '今日'),
                  NavigationDockDestination(glyph: KebiaoGlyphs.book, label: '课程'),
                  NavigationDockDestination(glyph: KebiaoGlyphs.settings, label: '我的'),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Surface(
      color: SurfaceLevel.page.colorOf(context.colorScheme),
      child: Row(
        children: [
          NavigationSidebar(
            selectedIndex: _tab,
            expanded: _sidebarExpanded,
            onSelected: (i) => setState(() => _tab = i),
            onToggle: () => setState(() => _sidebarExpanded = !_sidebarExpanded),
            destinations: const [
              SidebarDestination(glyph: KebiaoGlyphs.calendar, label: '周课表'),
              SidebarDestination(glyph: KebiaoGlyphs.clock, label: '今日日程'),
              SidebarDestination(glyph: KebiaoGlyphs.book, label: '全学期课程'),
              SidebarDestination(glyph: KebiaoGlyphs.settings, label: '我的'),
            ],
          ),
          Expanded(
            child: IndexedStack(index: _tab, children: _pages),
          ),
        ],
      ),
    );
  }
}
