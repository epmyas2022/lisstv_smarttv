import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/player_error_overlay.dart';
import 'package:material_ui/material_ui.dart';

class _ErrorHost extends StatefulWidget {
  const _ErrorHost({
    super.key,
    required this.retryFocusNode,
    required this.backFocusNode,
    required this.onRetry,
    required this.onBack,
  });

  final FocusNode retryFocusNode;
  final FocusNode backFocusNode;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  State<_ErrorHost> createState() => _ErrorHostState();
}

class _ErrorHostState extends State<_ErrorHost> {
  final FocusNode _rootFocusNode = FocusNode(debugLabel: 'test_root');
  bool _showError = false;

  void showError() => setState(() => _showError = true);

  @override
  void dispose() {
    _rootFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Focus(
        focusNode: _rootFocusNode,
        autofocus: true,
        child: Scaffold(
          body: _showError
              ? PlayerErrorOverlay(
                  message: 'Se interrumpió la reproducción del video.',
                  onRetry: widget.onRetry,
                  onBack: widget.onBack,
                  retryFocusNode: widget.retryFocusNode,
                  backFocusNode: widget.backFocusNode,
                )
              : const SizedBox.expand(),
        ),
      ),
    );
  }
}

void main() {
  testWidgets(
    'requests focus on Reintentar even when parent Focus already holds focus',
    (tester) async {
      final retryNode = FocusNode(debugLabel: 'retry');
      final backNode = FocusNode(debugLabel: 'back');
      addTearDown(retryNode.dispose);
      addTearDown(backNode.dispose);

      var retryCount = 0;
      var backCount = 0;
      final hostKey = GlobalKey<_ErrorHostState>();

      await tester.pumpWidget(
        _ErrorHost(
          key: hostKey,
          retryFocusNode: retryNode,
          backFocusNode: backNode,
          onRetry: () => retryCount++,
          onBack: () => backCount++,
        ),
      );
      await tester.pumpAndSettle();

      // Mount PlayerErrorOverlay dynamically while parent Focus holds focus
      hostKey.currentState!.showError();
      await tester.pumpAndSettle();

      expect(retryNode.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(retryCount, 1);
      expect(backCount, 0);
    },
  );

  testWidgets(
    'navigates between Reintentar and Volver with arrowRight/arrowLeft and activates Volver',
    (tester) async {
      final retryNode = FocusNode(debugLabel: 'retry');
      final backNode = FocusNode(debugLabel: 'back');
      addTearDown(retryNode.dispose);
      addTearDown(backNode.dispose);

      var retryCount = 0;
      var backCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayerErrorOverlay(
              message: 'Error de prueba',
              onRetry: () => retryCount++,
              onBack: () => backCount++,
              retryFocusNode: retryNode,
              backFocusNode: backNode,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(retryNode.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(backNode.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(backCount, 1);
      expect(retryCount, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(retryNode.hasPrimaryFocus, isTrue);
    },
  );
}
