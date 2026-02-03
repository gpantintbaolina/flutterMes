import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_frontend/conditional_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/header_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/operator_interface.dart';

class FilterInterface {
  HeaderInterface headerInterface;
  ConditionalInterface conditionalInterface;
  OperatorInterface operatorInterface;
  TextEditingController value;
  DateTime dateTime = DateTime.now();

  FilterInterface({
    required this.headerInterface,
    required this.conditionalInterface,
    required this.operatorInterface,
    required this.value,
  });

  setValue(String value) {
    this.value.text = value;
  }

  setHeaderInterface(HeaderInterface headerInterface) {
    this.headerInterface = headerInterface;
  }

  setConditionalInterface(ConditionalInterface conditionalInterface) {
    this.conditionalInterface = conditionalInterface;
  }

  setOperatorInterface(OperatorInterface operatorInterface) {
    this.operatorInterface = operatorInterface;
  }

  setDateTime(DateTime dateTime) {
    this.dateTime = dateTime;
  }

  Map<String, dynamic> toJson() {
    return {
      'headerInterface': headerInterface,
      'conditionalInterface': conditionalInterface,
      'operatorInterface': operatorInterface,
      'value': value,
    };
  }
}
