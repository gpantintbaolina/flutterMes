import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/traslate.dart';

class SelectComponent extends StatelessWidget {
  final List<DropdownMenuItem> items;
  final dynamic value;
  final String label;
  final void Function(dynamic)? onChanged;
  final void Function()? onTap;
  final String? Function(dynamic)? validator;
  final FocusNode? focusNode;
  const SelectComponent(
      {super.key,
      this.onTap,
      this.validator,
      this.focusNode,
      this.onChanged,
      required this.label,
      required this.items,
      required this.value});

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField(
      validator: validator,
      focusNode: focusNode,
      decoration: InputDecoration(
          filled: true,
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
          fillColor: Theme.of(context).colorScheme.surface),
      isExpanded: true,
      value: items.where((i) => i.value == value).length == 1 ? value : null,
      items: items,
      onChanged: onChanged,
      onTap: onTap,
    );
  }
}
