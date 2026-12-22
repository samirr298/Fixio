import 'package:fixio/model/user_model.dart';
import 'package:fixio/view/booking/booking_screen.dart';
import 'package:fixio/view/dashboard/dashboard_screen.dart';
import 'package:fixio/view/emergency/emergency_sos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final user = UserModel(
    uid: 'customer-1',
    fullName: 'A Customer',
    email: 'customer@example.com',
    phone: '555-0100',
    role: 'customer',
  );

  Future<void> pumpAtSize(
    WidgetTester tester,
    double width,
    double height,
    Widget child, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: Size(width, height),
          textScaler: TextScaler.linear(textScale),
        ),
        child: MaterialApp(home: child),
      ),
    );
    await tester.pump();
  }

  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.clearAllTestValues();
  });

  for (final width in [320.0, 360.0, 400.0]) {
    testWidgets('dashboard has no overflow at ${width.toInt()}px', (tester) async {
      await pumpAtSize(tester, width, 720, HomeContent(user: user));
      expect(tester.takeException(), isNull);
    });

    testWidgets('booking layout has no overflow at ${width.toInt()}px', (
      tester,
    ) async {
      await pumpAtSize(tester, width, 720, const CreateBookingScreen());
      expect(tester.takeException(), isNull);
    });

    testWidgets('emergency SOS has no overflow at ${width.toInt()}px', (
      tester,
    ) async {
      await pumpAtSize(tester, width, 720, const EmergencySosScreen());
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('dashboard tolerates large text', (tester) async {
    await pumpAtSize(tester, 320, 720, HomeContent(user: user), textScale: 1.3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('booking tolerates a simulated open keyboard', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 720),
          viewInsets: EdgeInsets.only(bottom: 280),
        ),
        child: const MaterialApp(home: CreateBookingScreen()),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
