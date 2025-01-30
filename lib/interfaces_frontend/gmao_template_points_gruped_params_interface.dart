import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_asset_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_monitereo_selector.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_parameter_type.dart';

class GmaoTemplatePointsGrupedParamsInterface {
  final int id;
  final int monitoringTemplateId;
  final int individualAssetId;
  final String parameterName;
  final int? parameterTypeId;
  final String? unitOfMeasurement;
  final dynamic valueMin;
  final dynamic valueMax;
  final dynamic valueExpect;
  final String nameMeasurement;
  final GmaoParameterType? parameterType;
  final int? requested;
  final Map others;
  final GmaoMonitereoSelector? gmaoMonitoreoSelector;
  final GmaoAssetInterface asset;
  final TextEditingController controller = TextEditingController();

  GmaoTemplatePointsGrupedParamsInterface(
      {required this.id,
      required this.monitoringTemplateId,
      required this.asset,
      this.parameterTypeId,
      required this.individualAssetId,
      required this.parameterName,
      this.unitOfMeasurement,
      this.requested,
      required this.valueExpect,
      required this.others,
      required this.valueMax,
      required this.gmaoMonitoreoSelector,
      required this.valueMin,
      required this.nameMeasurement,
      this.parameterType});

  factory GmaoTemplatePointsGrupedParamsInterface.fromJson(
      Map<String, dynamic> json) {
    return GmaoTemplatePointsGrupedParamsInterface(
      id: json['id'],
      parameterName: json['parameter_name'],
      parameterTypeId: json['parameter_type_id'],
      asset: GmaoAssetInterface.fromJson(json['individual_asset']),
      monitoringTemplateId: json['monitoring_template_id'],
      individualAssetId: json['individual_asset_id'],
      unitOfMeasurement: json['unit_of_measure'],
      valueMax: json['value_max'],
      valueMin: json['value_min'],
      requested: json['requested'],
      valueExpect: json['value_expect'],
      nameMeasurement: json['name_measurement'],
      parameterType: json['parameter_type'] is Map
          ? GmaoParameterType.fromJson(json['parameter_type'])
          : null,
      others: json,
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
