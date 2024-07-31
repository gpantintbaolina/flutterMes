import 'package:flutter/material.dart';

class MultipleSelectDropdown extends StatefulWidget {
  @override
  _MultipleSelectDropdownState createState() => _MultipleSelectDropdownState();
}

class _MultipleSelectDropdownState extends State<MultipleSelectDropdown> {
  final List<String> items = ['Item 1', 'Item 2', 'Item 3', 'Item 4'];
  final Set<String> selectedItems = {};

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      height: 300,
      child: Column(
        children: [
          DropdownButtonFormField(
            value: selectedItems.isEmpty ? null : selectedItems,
            onChanged: (value) {
              // El DropdownButtonFormField solo muestra el número de elementos seleccionados
            },
            items: [
              DropdownMenuItem(
                  child:
                      Text('${selectedItems.length} elementos seleccionados'))
            ],
          ),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                return CheckboxListTile(
                  title: Text(items[index]),
                  value: selectedItems.contains(items[index]),
                  onChanged: (value) {
                    // setState(() {
                    //   if (value!) {
                    //     selectedItems.add(items[index]);
                    //   } else {
                    //     selectedItems.remove(items[index]);
                    //   }
                    // });
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
