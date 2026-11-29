import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';

void main() {
  group('TvFocusable', () {
    testWidgets('triggers onSelect on Select and Enter keys', (tester) async {
      var selectCount = 0;
      var focusedState = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TvFocusable(
              autofocus: true,
              onFocusChange: (focused) => focusedState = focused,
              onSelect: () => selectCount++,
              child: const SizedBox(width: 120, height: 60, child: Text('Item')),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(focusedState, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(selectCount, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selectCount, 2);
    });

    testWidgets('triggers onLongPress on ContextMenu key', (tester) async {
      var menuCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TvFocusable(
              autofocus: true,
              onLongPress: () => menuCount++,
              child: const SizedBox(width: 120, height: 60, child: Text('Card')),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      expect(menuCount, 1);
    });
  });
}
