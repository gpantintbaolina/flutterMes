import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_asset_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_monitereo_selector.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_parameter_type.dart';

class GmaoTemplatePointsGrupedParamsInterface {
  final int id;
  final int monitoringTemplateId;
  final int? individualAssetId;
  final String parameterName;
  final int? parameterTypeId;
  final String? unitOfMeasurement;
  final String? valueMin;
  final String? valueMax;
  final String? valueExpect;
  final String nameMeasurement;
  final GmaoParameterType? parameterType;
  final int? requested;
  final Map others;
  final GmaoMonitereoSelector? gmaoMonitoreoSelector;
  final GmaoAssetInterface? asset;
  final String groupKey;
  final TextEditingController controller = TextEditingController();
  final FocusNode focusNode = FocusNode();

  GmaoTemplatePointsGrupedParamsInterface(
      {required this.id,
      required this.monitoringTemplateId,
      this.asset,
      this.parameterTypeId,
      required this.individualAssetId,
      required this.parameterName,
      this.unitOfMeasurement,
      this.requested,
      this.valueExpect,
      required this.others,
      this.valueMax,
      required this.gmaoMonitoreoSelector,
      this.valueMin,
      required this.nameMeasurement,
      required this.groupKey,
      this.parameterType});

  factory GmaoTemplatePointsGrupedParamsInterface.fromJson(
      Map<String, dynamic> json,
      {required String groupKey}) {
    print(
        'Parsing GmaoTemplatePointsGrupedParamsInterface from JSON: $json with groupKey: $groupKey');
    return GmaoTemplatePointsGrupedParamsInterface(
      id: json['id'],
      parameterName: json['parameter_name'],
      parameterTypeId: json['parameter_type_id'],
      asset: json['individual_asset'] != null
          ? GmaoAssetInterface.fromJson(json['individual_asset'])
          : null,
      monitoringTemplateId: json['monitoring_template_id'],
      individualAssetId: json['individual_asset_id'] as int?,
      unitOfMeasurement: json['unit_of_measure'],
      valueMax: json['max_value'],
      valueMin: json['min_value'],
      requested: json['requested'],
      valueExpect: json['value_expect'],
      nameMeasurement: json['name_measurement'],
      parameterType: json['parameter_type'] is Map
          ? GmaoParameterType.fromJson(json['parameter_type'])
          : null,
      others: json,
      groupKey: groupKey,
      gmaoMonitoreoSelector: json['selector'] is Map
          ? GmaoMonitereoSelector.fromJson(json['selector'])
          : null,
    );
  }

  bool isRequired() {
    return requested != null;
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
    };
  }
}
