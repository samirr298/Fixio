import 'package:fixio/widgets/common/slide_to_accept.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('supports an accessible action and locks after success', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SlideToAccept(
            label: 'Slide to accept',
            onAccepted: () async {
              calls++;
              return true;
            },
          ),
        ),
      ),
    );

    expect(
      tester
          .getSize(find.byKey(const ValueKey('slide-to-accept-surface')))
          .height,
      60,
    );
    await tester.tap(find.text('Accept without sliding'));
    await tester.pumpAndSettle();

    expect(calls, 1);
    final acceptedButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Accepted'),
    );
    expect(acceptedButton.onPressed, isNull);
  });

  testWidgets('successful slide invokes acceptance once', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SlideToAccept(
            label: 'Slide to accept',
            onAccepted: () async {
              calls++;
              return true;
            },
          ),
        ),
      ),
    );

    final track = tester.getRect(
      find.byKey(const ValueKey('slide-to-accept-track')),
    );
    final gesture = await tester.startGesture(
      Offset(track.left + 28, track.center.dy),
    );
    await gesture.moveTo(Offset(track.right - 28, track.center.dy));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Accepted'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('shows an inline retry message after failure', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SlideToAccept(
            label: 'Slide to accept',
            onAccepted: () async => false,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Accept without sliding'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not complete this action. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Accept without sliding'), findsOneWidget);
  });
}
