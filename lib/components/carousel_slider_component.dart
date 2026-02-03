import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';

class CarouselSliderComponent extends StatelessWidget {
  final List<Widget>? items;
  final double? height;
  final bool? pageSnapping;
  final double? viewportFraction;
  final int? initialPage;
  final CarouselSliderController? controller;

  const CarouselSliderComponent(
      {super.key,
      required this.items,
      this.height,
      this.pageSnapping,
      this.controller,
      this.initialPage,
      this.viewportFraction});

  @override
  Widget build(BuildContext context) {
    return CarouselSlider(
      items: items,
      carouselController: controller,
      options: CarouselOptions(
        height: height,
        initialPage: initialPage ?? 0,
        pageSnapping: pageSnapping ?? true,
        viewportFraction: viewportFraction ?? 1,
      ),
    );
  }
}
