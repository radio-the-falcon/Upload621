import 'package:flutter/material.dart';

/// Brand title displaying the app icon followed by bold "Upload621" text.
class AppBrandTitle extends StatelessWidget {
  const AppBrandTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset('assets/app_icon.png', width: 28, height: 28),
        const SizedBox(width: 10),
        const Flexible(
          child: Text(
            'Upload621',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
