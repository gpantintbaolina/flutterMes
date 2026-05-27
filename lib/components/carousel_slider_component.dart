import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';

class CarouselSliderComponent extends StatefulWidget {
  final List<Widget>? items;
  final double? height;
  final bool? pageSnapping;
  final double? viewportFraction;
  final int? initialPage;
  final CarouselSliderController? controller;
  final PageController? pageController;

  const CarouselSliderComponent(
      {super.key,
      required this.items,
      this.height,
      this.pageSnapping,
      this.controller,
      this.initialPage,
      this.viewportFraction,
      this.pageController});

  @override
  State<CarouselSliderComponent> createState() =>
      _CarouselSliderComponentState();
}

class _CarouselSliderComponentState extends State<CarouselSliderComponent> {
  final Map<int, double> _heights = {};
  int _currentPage = 0;

  double get _currentHeight =>
      _heights[_currentPage] ?? _heights.values.firstOrNull ?? 200.0;

  @override
  Widget build(BuildContext context) {
    if (widget.height != null) {
      return CarouselSlider(
        items: widget.items,
        carouselController: widget.controller,
        options: CarouselOptions(
          height: widget.height,
          initialPage: widget.initialPage ?? 0,
          pageSnapping: widget.pageSnapping ?? true,
          viewportFraction: widget.viewportFraction ?? 1,
        ),
      );
    }

    // Adaptive height: PageView that measures each page's natural height
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: SizedBox(
        height: _currentHeight,
        child: PageView.builder(
          controller: widget.pageController,
          physics: widget.pageSnapping != false
              ? const PageScrollPhysics()
              : const BouncingScrollPhysics(),
          onPageChanged: (index) {
            setState(() => _currentPage = index);
          },
          itemCount: widget.items?.length ?? 0,
          itemBuilder: (context, index) {
            return OverflowBox(
              minHeight: 0,
              maxHeight: double.infinity,
              alignment: Alignment.topCenter,
              child: _SizeReportingWidget(
                onSizeChange: (size) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _heights[index] != size.height) {
                      setState(() => _heights[index] = size.height);
                    }
                  });
                },
                child: widget.items![index],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SizeReportingWidget extends StatefulWidget {
  final Widget child;
  final ValueChanged<Size> onSizeChange;

  const _SizeReportingWidget(
      {required this.child, required this.onSizeChange});

  @override
  State<_SizeReportingWidget> createState() => _SizeReportingWidgetState();
}

class _SizeReportingWidgetState extends State<_SizeReportingWidget> {
  Size? _oldSize;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _notifySize());
    return widget.child;
  }

  void _notifySize() {
    if (!mounted) return;
    final size = context.size;
    if (size != null && _oldSize != size) {
      _oldSize = size;
      widget.onSizeChange(size);
    }
  }
}
