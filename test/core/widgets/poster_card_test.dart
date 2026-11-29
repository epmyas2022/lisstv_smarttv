import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/widgets/media/poster_card.dart';

void main() {
  testWidgets('PosterCard renders cleaned title, year, rating and invokes onSelect', (
    tester,
  ) async {
    var selected = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: 300,
            child: PosterCard(
              autofocus: true,
              title: 'InceptionInception',
              imageUrl: '',
              year: 'Estreno 2010',
              rating: '★ 8.8',
              onSelect: () => selected = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Inception'), findsOneWidget);
    expect(find.text('2010'), findsOneWidget);
    expect(find.text('8.8'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, isTrue);
  });
}
