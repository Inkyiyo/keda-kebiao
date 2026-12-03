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
    await tester.pumpAndSettle();

    // After entering demo mode, Week 12 timetable should be visible
    expect(find.text('第 12 周'), findsOneWidget);
    expect(find.text('高等数学 A(2)'), findsWidgets);
  });
}
