class Validators {
  String? noNullField(value) {
    final validateString = value.toString();
    if (validateString == 'null' || validateString.isEmpty) {
      return 'Este campo es requerido';
    }
    return null;
  }

  String? checkLengthCard(value) {
    if (value.length > 20) {
      return 'Una tarjeta solo posee 20 caracteres';
    }
    return null;
  }

  String? zeroToFifty(value) {
    if (value.length == null ||
        !RegExp(r'^(5[0-9]|[0-4][0-9]|[0-9])$').hasMatch(value)) {
      return 'Solo pude contener números del 0 al 59';
    }
    return null;
  }

  String? emailField(value) {
    if (value == null ||
        value.isEmpty ||
        !RegExp(r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+")
            .hasMatch(value)) {
      return 'Correo insertado no valido';
    }
    return null;
  }

  String? stringNoNumbersField(value) {
    if (value == null || value.isEmpty || !RegExp('[a-zA-Z]').hasMatch(value)) {
      return 'El campo insertado contiene caracteres no validos';
    }
    return null;
  }
}
