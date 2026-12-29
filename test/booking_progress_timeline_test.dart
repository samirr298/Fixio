import 'package:fixio/widgets/common/booking_progress_timeline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('timeline fits a narrow dark-mode screen', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: BookingProgressTimeline(
              status: 'completion_pending_customer',
              technicianCompleted: true,
              customerCompleted: false,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Booking progress'), findsOneWidget);
    expect(
      find.text(
        'Waiting for you to confirm the completed work or report a problem.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
