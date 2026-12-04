import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/widgets/layout/provider_selector_dialog.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/provider_info.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ProviderSelectorDialog', () {
    testWidgets('scrolls without overflow when provider list is large', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final providers = List.generate(
        20,
        (index) => ProviderInfo(
          id: 'provider_$index',
          name: 'Servidor $index',
          enabled: index != 5,
          disabledReason: index == 5 ? 'Mantenimiento' : null,
          supportsMovies: true,
          supportsSeries: true,
        ),
      );

      String? selectedId;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => ProviderSelectorDialog(
                      providers: providers,
                      activeProviderId: 'provider_0',
                      onSelected: (id) => selectedId = id,
                    ),
                  ),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Seleccionar proveedor'), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsOneWidget);

      final lastItem = find.text('Servidor 19');
      await tester.ensureVisible(lastItem);
      await tester.pumpAndSettle();
      await tester.tap(lastItem);
      await tester.pumpAndSettle();

      expect(selectedId, 'provider_19');
      expect(find.text('Seleccionar proveedor'), findsNothing);
    });
  });
}
