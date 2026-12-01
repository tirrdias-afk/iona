import 'package:flutter/material.dart';

import '../iona_math.dart';

/// Держит кадр 402×874 по центру экрана и масштабирует его целиком,
/// как это делал fit() в веб-превью.
class DesignStage extends StatelessWidget {
  const DesignStage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.center,
          child: SizedBox(
            width: kIonaW,
            height: kIonaH,
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}
