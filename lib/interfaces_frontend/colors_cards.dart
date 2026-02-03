import 'package:flutter/material.dart';

class ColorsCards {
  final String key;
  final Map<String, Color> colors;

  ColorsCards({
    required this.key,
    required this.colors,
  });

  factory ColorsCards.fromJson(Map<String, dynamic> json) {
    return ColorsCards(key: json['key'], colors: json['colors']);
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
