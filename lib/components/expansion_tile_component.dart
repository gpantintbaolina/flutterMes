import 'package:flutter/material.dart';

class ExpansionTileComponent extends StatelessWidget {
  final Widget childTitle;
  final List<Widget> children;
  const ExpansionTileComponent(
      {super.key, required this.childTitle, required this.children});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        trailing: const SizedBox(),
        title: childTitle,
        children: children,
      ),
    );
  }
}
