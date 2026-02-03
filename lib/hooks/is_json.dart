import 'dart:convert';

isJSON(String str) {
  try {
    return jsonDecode(str); // Intenta decodificar el string
  } catch (e) {
    return null; // Si ocurre una excepción, no es un JSON válido
  }
}
