import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class QueueGoLogo extends StatelessWidget {
  final double height;

  const QueueGoLogo({super.key, this.height = 40});

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/images/queuego_logo.svg',
      height: height,
      semanticsLabel: 'QueueGo',
    );
  }
}
