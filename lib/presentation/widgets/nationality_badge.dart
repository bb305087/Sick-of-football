import 'package:flutter/material.dart';

import '../../core/utils/nationality_flag.dart';

class NationalityBadge extends StatelessWidget {
  final String? nationality;
  final Widget child;
  final double size;

  const NationalityBadge({
    super.key,
    required this.nationality,
    required this.child,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final flag = flagEmojiForNationality(nationality);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(child: child),
          if (flag != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Semantics(
                label: 'Flaga narodowości: $nationality',
                child: Container(
                  padding: const EdgeInsets.all(1),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1),
                  ),
                  child: Text(flag, style: const TextStyle(fontSize: 14)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
