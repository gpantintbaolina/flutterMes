import 'package:flutter/material.dart';

class ImageNetworkComponent extends StatelessWidget {
  final String url;
  const ImageNetworkComponent({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Image.network(url);
  }
}
