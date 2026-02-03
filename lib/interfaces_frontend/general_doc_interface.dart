import 'package:flutter_application_1/final/format_images.dart';

class GeneralDocInterface {
  final String name;
  final String url;
  GeneralDocInterface({required this.name, required this.url});

  factory GeneralDocInterface.fromJson(Map<String, dynamic> json) {
    return GeneralDocInterface(name: json['name'], url: json['doc']);
  }

  bool isValidPhoto() {
    return formatImages.contains(url.split('.').last);
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
