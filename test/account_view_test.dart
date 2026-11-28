import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soundify/ui/account.dart';
import 'package:soundify/ui/common.dart';

Widget _phone(Widget view) => MaterialApp(
  locale: const Locale('fa'),
  supportedLocales: const [Locale('fa')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: soundifyTheme(),
  home: view,
);

void main() {
  testWidgets('onboarding pages fit a narrow RTL phone', (tester) async {
    tester.view.physicalSize = const Size(350, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_phone(const OnboardingView()));
    final first = find.text('موسیقی دلخواهت را پیدا کن');
    expect(first, findsOneWidget);
    expect(Directionality.of(tester.element(first)), TextDirection.rtl);

    await tester.tap(find.text('بعدی'));
    await tester.pumpAndSettle();
    expect(find.text('کتابخانه‌ات را بساز'), findsOneWidget);

    await tester.tap(find.text('بعدی'));
    await tester.pumpAndSettle();
    expect(find.text('با صفحهٔ خاموش هم گوش کن'), findsOneWidget);
    expect(find.text('شروع'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sign-in rejects malformed input before going online', (
    tester,
  ) async {
    await tester.pumpWidget(_phone(const AccountView()));

    await tester.enterText(find.byKey(const ValueKey('email')), 'bad@');
    await tester.tap(find.widgetWithText(FilledButton, 'ورود'));
    await tester.pump();

    expect(find.text('ایمیل معتبر وارد کنید.'), findsOneWidget);
    expect(find.text('رمز باید دست‌کم ۸ نویسه داشته باشد.'), findsOneWidget);
  });
}
