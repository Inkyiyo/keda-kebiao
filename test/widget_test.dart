import 'dart:convert';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keda_kebiao/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('KebiaoApp boots into PrismApp login screen and enters demo mode',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: KebiaoApp()));
    await tester.pumpAndSettle();

    expect(find.text('科大课表'), findsOneWidget);
    expect(find.text('先体验演示课表'), findsOneWidget);

    await tester.tap(find.text('先体验演示课表'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.text('第 12 周'), findsOneWidget);
    expect(find.text('高等数学 A(2)'), findsWidgets);
  });

  testWidgets('KebiaoApp boots cleanly on mobile viewport from real logged-in state',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Simulate real logged-in user upgrading (demo: false, schedule == null initially!)
    SharedPreferences.setMockInitialValues({
      'kebiao_flutter_state_v2': jsonEncode({
        'demo': false,
        'username': '2023000001',
        'campus': 'main',
        'token': 'fake_token_12345678901234567890',
        'activeTermId': 'term_default',
        'terms': [
          {
            'id': 'term_default',
            'name': '2026-2027 第一学期',
            'termStart': '2026-09-06',
            'totalWeeks': 20,
          }
        ],
        'overlays': [],
        'themeMode': 'system',
        'colorStyle': 'vivid',
      }),
    });

    await tester.pumpWidget(const ProviderScope(child: KebiaoApp()));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    for (final label in ['今日', '课程', '我的', '课表']) {
      final finder = find.text(label);
      if (finder.evaluate().isNotEmpty) {
        await tester.tap(finder.last, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 300));
      }
    }
    expect(tester.takeException(), isNull);
  });
}
