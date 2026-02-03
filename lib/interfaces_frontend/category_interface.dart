import 'package:flutter/material.dart';

abstract class CategoryRaw {
  late int id;
  late String name;
  late String keyName;
  late IconData icon;
  late String redirectList;
  late Function onClickList;
}

class CategoryInterface implements CategoryRaw {
  @override
  int id;
  @override
  String name;
  @override
  String keyName;
  @override
  String redirectList;
  @override
  IconData icon;
  @override
  Function onClickList;
  CategoryInterface(
      {required this.id,
      required this.name,
      required this.keyName,
      required this.redirectList,
      required this.icon,
      required this.onClickList});
}
