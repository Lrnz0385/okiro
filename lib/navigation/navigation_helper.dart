import 'package:flutter/material.dart';

class DirectionalPageRoute extends PageRouteBuilder {
  final Widget child;
  final AxisDirection direction;

  DirectionalPageRoute({
    required this.child,
    required this.direction,
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 300),
          reverseTransitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (context, animation, secondaryAnimation) => child,
        );

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    return SlideTransition(
      position: Tween<Offset>(
        begin: _getBeginOffset(),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOut,
      )),
      child: child,
    );
  }

  Offset _getBeginOffset() {
    switch (direction) {
      case AxisDirection.up:
        return const Offset(0, 1);
      case AxisDirection.down:
        return const Offset(0, -1);
      case AxisDirection.right:
        return const Offset(-1, 0);
      case AxisDirection.left:
        return const Offset(1, 0);
    }
  }
}

// Navigation Helper
void navigateWithDirection(BuildContext context, String routeName, Widget screen, int currentIndex, int targetIndex, {bool replace = false}) {
  final direction = targetIndex > currentIndex ? AxisDirection.left : AxisDirection.right;
  
  final route = DirectionalPageRoute(
    child: screen,
    direction: direction,
    settings: RouteSettings(name: routeName),
  );

  if (replace) {
    Navigator.pushReplacement(context, route);
  } else {
    Navigator.push(context, route);
  }
}
