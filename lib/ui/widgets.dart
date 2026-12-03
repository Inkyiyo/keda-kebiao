import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

PreferredSizeWidget prismBar({
  Widget? leading,
  Widget? title,
  List<Widget> actions = const [],
}) =>
    PreferredSize(
      preferredSize: const Size.fromHeight(56),
      child: Builder(
        builder: (context) => DecoratedBox(
          decoration: BoxDecoration(
            color: SurfaceLevel.page.colorOf(context.colorScheme).withValues(alpha: 0.92),
          ),
          child: AppBar(
            leading: leading,
            title: title,
            actions: actions,
          ),
        ),
      ),
    );
