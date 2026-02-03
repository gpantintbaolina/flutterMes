import 'package:flutter_application_1/final/format_images.dart';
import 'package:flutter_application_1/interfaces_frontend/general_doc_interface.dart';

class GmaoAssetInterface {
  final int id;
  final Map others;
  final String? codeCompany;
  final String? name;
  final String? photo;
  final List<GeneralDocInterface> docs;
  final List<GeneralDocInterface> manuals;

  GmaoAssetInterface(
      {required this.id,
      required this.others,
      this.photo,
      this.codeCompany,
      this.name,
      required this.docs,
      required this.manuals});

  factory GmaoAssetInterface.fromJson(Map<String, dynamic> json) {
    return GmaoAssetInterface(
        id: json['id'],
        others: json,
        docs: json['docs'] ?? [],
        manuals: json['manuals'] ?? [],
        codeCompany: json['code_company'],
        name: json['asset']?['name'],
        photo: json['photo']);
  }

  Map<String, dynamic> toJson() {
    return {};
  }

  bool isValidPhoto() {
    return photo != null && formatImages.contains(photo!.split('.').last);
  }
}
