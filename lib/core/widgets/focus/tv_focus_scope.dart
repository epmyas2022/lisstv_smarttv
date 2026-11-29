import 'package:material_ui/material_ui.dart';

class TvFocusGroup extends StatelessWidget {
  const TvFocusGroup({
    super.key,
    required this.child,
    this.policy,
  });

  final Widget child;
  final FocusTraversalPolicy? policy;

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      policy: policy ?? ReadingOrderTraversalPolicy(),
      child: child,
    );
  }
}
