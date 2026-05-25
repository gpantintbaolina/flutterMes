import 'package:flutter_application_1/interfaces_frontend/gmao_template_points_gruped_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_template_points_gruped_params_interface.dart';

class GmaoMonitoreoInterface {
  final int id;
  final String? code;
  final String? creatorName;
  final String? name;
  final String? nameOfApprover;
  final String? registrationDate;
  final String? version;
  final Map others;
  final List<GmaoTemplatePointsGrupedInterface> gmaoTemplatePointsGruped;
  final List<GmaoTemplatePointsGrupedParamsInterface> templatePoints;

  GmaoMonitoreoInterface({
    required this.id,
    required this.others,
    required this.gmaoTemplatePointsGruped,
    required this.templatePoints,
    this.code,
    this.creatorName,
    this.name,
    this.nameOfApprover,
    this.registrationDate,
    this.version,
  });

  factory GmaoMonitoreoInterface.fromJson(Map<String, dynamic> json) {
    print('Parsing GmaoMonitoreoInterface from JSON: $json');
    return GmaoMonitoreoInterface(
      id: json['id'],
      others: json,
      code: json['code'],
      creatorName: json['creator_name'],
      name: json['name'],
      nameOfApprover: json['name_of_approver'],
      registrationDate: json['registration_date'],
      version: json['version'],
      gmaoTemplatePointsGruped: json['templatePointsGrouped'] is List
          ? json['templatePointsGrouped']
              .map<GmaoTemplatePointsGrupedInterface>(
                  (e) => GmaoTemplatePointsGrupedInterface.fromJson(e))
              .toList()
          : [],
      templatePoints: json['template_points'] is List
          ? json['template_points']
              .map<GmaoTemplatePointsGrupedParamsInterface>((e) {
              final int? assetId = e['individual_asset_id'] as int?;
              final String gKey = assetId != null
                  ? 'id_$assetId'
                  : 'name_${e['name_measurement']}';
              return GmaoTemplatePointsGrupedParamsInterface.fromJson(
                  e as Map<String, dynamic>,
                  groupKey: gKey);
            }).toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
    };
  }
}
