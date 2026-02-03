import 'package:flutter_application_1/interfaces_frontend/gmao_monitoreo_selector_option.dart';

class GmaoMonitereoSelector {
  final int id;
  final String name;
  final String description;
  final Map others;
  final List<GmaoMonitoreoSelectorOption> gmaoMonitereoSelectorOption;
  dynamic choiced;

  GmaoMonitereoSelector(
      {required this.id,
      required this.description,
      required this.others,
      required this.name,
      this.choiced,
      required this.gmaoMonitereoSelectorOption});

  factory GmaoMonitereoSelector.fromJson(Map<String, dynamic> json) {
    return GmaoMonitereoSelector(
      id: json['id'],
      others: json,
      name: json['name'],
      gmaoMonitereoSelectorOption: json['options']
          .map<GmaoMonitoreoSelectorOption>(
              (e) => GmaoMonitoreoSelectorOption.fromJson(e))
          .toList(),
      description: json['description'],
    );
  }

  updateChoiced(dynamic a) {
    choiced = a;
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
    };
  }
}
