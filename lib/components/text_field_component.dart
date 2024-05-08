import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TextFieldComponent extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final void Function(String)? onChanged;
  final bool? obscureText;
  final bool? enabled;
  final bool? onlyNumbers;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final Color? bgColor;
  final bool? putBorder;
  final void Function()? onTap;
  final int? maxLines;
  final String? Function(String?)? validator;
  const TextFieldComponent(
      {super.key,
      this.validator,
      this.onlyNumbers,
      this.bgColor,
      this.enabled,
      this.onChanged,
      this.onTap,
      this.putBorder,
      this.obscureText,
      this.maxLines,
      this.suffixIcon,
      this.prefixIcon,
      required this.label,
      this.controller});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // height: ,
      child: TextFormField(
        onTap: onTap,
        enabled: enabled,
        obscureText: obscureText ?? false,
        controller: controller,
        onChanged: onChanged,
        maxLines: maxLines,
        validator: validator,
        inputFormatters: onlyNumbers == true
            ? <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly]
            : null, // Only numbers can
        // style: TextStyle(backgroundColor: Colors.blue),
        decoration: InputDecoration(
          suffixIcon: suffixIcon,
          prefixIcon: prefixIcon,
          filled: true,
          fillColor: bgColor,
          floatingLabelStyle:
              const TextStyle(inherit: true, fontWeight: FontWeight.bold),
          labelText: label,
          labelStyle: TextStyle(color: Theme.of(context).colorScheme.primary),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.primary,
              )),
          disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.grey)),
          errorBorder: OutlineInputBorder(
              borderSide:
                  BorderSide(color: Theme.of(context).colorScheme.error),
              borderRadius: BorderRadius.circular(12)),
          // focusedErrorBorder: OutlineInputBorder(
          //   borderSide:
          //       BorderSide(color: Theme.of(context).colorScheme.error),
          //   borderRadius: BorderRadius.circular(12),
          // ),
          errorMaxLines: 1,
          // errorStyle:
          //     const TextStyle(fontSize: 12, overflow: TextOverflow.visible),
        ),
      ),
    );
  }
}
