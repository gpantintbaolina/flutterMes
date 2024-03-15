import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/subrayed_txt_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/config/colors_compoents.dart';
import 'package:flutter_application_1/final/categories.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';
import 'package:flutter_application_1/interfaces/category_interface.dart';
import 'package:go_router/go_router.dart';

class ListServicesPage extends StatefulWidget {
  const ListServicesPage({super.key});

  @override
  State<ListServicesPage> createState() => _ListServicesPageState();
}

class _ListServicesPageState extends State<ListServicesPage> {
  List<CategoryInterface> categories = [...categoriesFinal];
  List<Widget> handleSwitch() {
    List<Widget> widgetCategories = [];
    for (var element in categories) {
      widgetCategories.add(TextButton(
        onPressed: () {
          context.go(element.redirectList);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Container(
              width: 90,
              // height: 90,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  // color: element.color,
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(element.icon),
            ),
            TextSingleComponent(
                textContent: reduceString(element.name, longitudMaxima: 20))
          ],
        ),
      ));
    }
    return widgetCategories;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(24),
        width: MediaQuery.of(context).size.width,
        // height: 300,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: colorsDefaults.background),
        child: Column(
          // crossAxisCount: 1,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: SubrayedTxtComponent(
                        color: colorsDefaults.primary,
                        textContent: 'Servicios'),
                  ),
                ],
              ),
            ),
            const Divider(),
            SizedBox(
              width: 320,
              child: GridView.count(
                  scrollDirection: Axis.vertical,
                  shrinkWrap: true,
                  crossAxisCount: 3,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [...handleSwitch()]),
            ),
          ],
        ),
      ),
    );
  }
}
