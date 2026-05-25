import 'package:flutter_application_1/interfaces_frontend/gmao_template_points_gruped_params_interface.dart';

class GmaoTemplatePointsGrupedInterface {
  final int? id;
  final String? name;
  final int? individualAssetId;
  final Map others;
  final List<GmaoTemplatePointsGrupedParamsInterface> templatePointsGroupeds;

  GmaoTemplatePointsGrupedInterface({
    this.id,
    required this.individualAssetId,
    required this.others,
    required this.templatePointsGroupeds,
    this.name,
  });

  String get groupKey =>
      individualAssetId != null ? 'id_$individualAssetId' : 'name_$name';

  factory GmaoTemplatePointsGrupedInterface.fromJson(
      Map<String, dynamic> json) {
    final int? assetId = json['individual_asset_id'] as int?;
    final String? groupName = json['name'] as String?;
    final String gKey =
        assetId != null ? 'id_$assetId' : 'name_$groupName';
    return GmaoTemplatePointsGrupedInterface(
      id: json['id'],
      others: json,
      name: groupName,
      individualAssetId: assetId,
      templatePointsGroupeds: (json['parameters'] as List)
          .map((e) => GmaoTemplatePointsGrupedParamsInterface.fromJson(
              e as Map<String, dynamic>,
              groupKey: gKey))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
    };
  }
}
