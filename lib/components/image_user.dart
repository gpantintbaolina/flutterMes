import 'package:flutter/material.dart';
import 'package:flutter_application_1/hooks/user.dart';

class ImageUserComponent extends StatelessWidget {
  final String path;
  const ImageUserComponent({super.key, required this.path});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        returnLink(context: context, path: path),
        scale: 3,
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
      ),
    );
  }
}
