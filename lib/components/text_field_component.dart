import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/config/traslate.dart';

class TextFieldComponent extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final void Function(String)? onChanged;
  final bool? obscureText;
  final bool? enabled;
  final List<TextInputFormatter>? formattings;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final Color? bgColor;
  final bool? putBorder;
  final void Function()? onTap;
  final int? maxLines;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;
  final FocusNode? focusNode;
  final bool? readOnly;
  const TextFieldComponent(
      {super.key,
      this.keyboardType,
      this.onFieldSubmitted,
      this.validator,
      this.formattings,
      this.bgColor,
      this.enabled,
      this.onChanged,
      this.onTap,
      this.putBorder,
      this.obscureText,
      this.maxLines,
      this.suffixIcon,
      this.prefixIcon,
      this.focusNode,
      this.readOnly,
      required this.label,
      this.controller});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      onTap: onTap,
      enabled: enabled,
      obscureText: obscureText ?? false,
      controller: controller,
      onChanged: onChanged,
      maxLines: maxLines,
      focusNode: focusNode,
      onFieldSubmitted: onFieldSubmitted,
      keyboardType: keyboardType,
      validator: validator,
      readOnly: readOnly ?? false,
      inputFormatters: formattings, // Only numbers can
      // style: TextStyle(backgroundColor: Colors.blue),
      decoration: InputDecoration(
        suffixIcon: suffixIcon,
        prefixIcon: prefixIcon,
        filled: true,
        fillColor: bgColor ?? Theme.of(context).colorScheme.surface,
        floatingLabelStyle: TextStyle(
            inherit: true,
            // fontWeight: FontWeight.bold,
            color: enabled == false
                ? Theme.of(context).colorScheme.outline
                : Theme.of(context).colorScheme.primary),
        labelText: validator == null
            ? traslate(context: context, code: label)
            : '${traslate(context: context, code: label)} *',
        labelStyle: TextStyle(
            color: enabled == false
                ? Theme.of(context).colorScheme.outline
                : Theme.of(context).colorScheme.primary),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.primary,
            )),

        disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                BorderSide(color: Theme.of(context).colorScheme.outline)),
        errorBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
            borderRadius: BorderRadius.circular(12)),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
          borderRadius: BorderRadius.circular(12),
        ),
        // floatingLabelBehavior: FloatingLabelBehavior.always,
        // border: OutlineInputBorder(
        //     borderRadius: BorderRadius.circular(12),
        //     borderSide:
        //         BorderSide(color: Theme.of(context).colorScheme.primary)),
        // focusedBorder: OutlineInputBorder(
        //     borderRadius: BorderRadius.circular(12),
        //     borderSide:
        //         BorderSide(color: Theme.of(context).colorScheme.primary)),
        errorMaxLines: 1,
        // errorStyle:
        //     const TextStyle(fontSize: 12, overflow: TextOverflow.visible),
      ),
    );
  }
}
