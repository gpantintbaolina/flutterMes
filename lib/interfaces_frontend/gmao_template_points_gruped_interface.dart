import 'package:flutter_application_1/interfaces_frontend/gmao_template_points_gruped_params_interface.dart';

class GmaoTemplatePointsGrupedInterface {
  final int? id;
  final String? name;
  final int individualAssetId;
  final Map others;
  final List<GmaoTemplatePointsGrupedParamsInterface> templatePointsGroupeds;

  GmaoTemplatePointsGrupedInterface({
    this.id,
    required this.individualAssetId,
    required this.others,
    required this.templatePointsGroupeds,
    this.name,
  });

  factory GmaoTemplatePointsGrupedInterface.fromJson(
      Map<String, dynamic> json) {
    return GmaoTemplatePointsGrupedInterface(
      id: json['id'],
      others: json,
      name: json['name'],
      individualAssetId: json['individual_asset_id'],
      templatePointsGroupeds: (json['parameters'] as List)
          .map((e) => GmaoTemplatePointsGrupedParamsInterface.fromJson(e))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
    };
  }
}
