import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/traslate.dart';

class SelectComponent extends StatelessWidget {
  final List<DropdownMenuItem> items;
  final dynamic value;
  final String label;
  final void Function(dynamic)? onChanged;
  final void Function()? onTap;
  final String? Function(dynamic)? validator;
  const SelectComponent(
      {super.key,
      this.onTap,
      this.validator,
      this.onChanged,
      required this.label,
      required this.items,
      required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField(
          validator: validator,
          decoration: InputDecoration(
              label: Text(
                validator == null
                    ? traslate(context: context, code: label)
                    : '${traslate(context: context, code: label)} *',
                style: TextStyle(
                    // fontWeight: FontWeight.bold,
                    color: onChanged == null
                        ? Theme.of(context).colorScheme.outline
                        : Theme.of(context).colorScheme.primary),
              ),
              // floatingLabelBehavior: FloatingLabelBehavior.always,
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: onChanged == null
                        ? Theme.of(context).colorScheme.outline
                        : Theme.of(context).colorScheme.primary,
                  )),
              disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: Theme.of(context).colorScheme.outline)),
              errorBorder: OutlineInputBorder(
                  borderSide:
                      BorderSide(color: Theme.of(context).colorScheme.error),
                  borderRadius: BorderRadius.circular(12)),
              fillColor: Theme.of(context).colorScheme.background),
          isExpanded: true,
          value: value,
          items: items,
          onChanged: onChanged,
          onTap: onTap,
        )

        // Wrap(
        //   direction: Axis.horizontal,
        //   children:createChip() ,
        // )
      ],
    );
  }
}
