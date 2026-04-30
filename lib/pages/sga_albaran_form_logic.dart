/// Lógica pura extraída de [SgaAlbaranForm] para permitir tests unitarios
/// sin contexto ni widgets.
class SgaAlbaranFormLogic {
  SgaAlbaranFormLogic._();

  /// `true` si todos los productos tienen `albaranCheck == true` y la lista
  /// no está vacía.
  static bool allAlbaranChecked(List<Map<String, dynamic>> products) =>
      products.isNotEmpty && products.every((p) => p['albaranCheck'] == true);

  /// `true` si todos los productos tienen `priceCheck == true` y la lista
  /// no está vacía.
  static bool allPriceChecked(List<Map<String, dynamic>> products) =>
      products.isNotEmpty && products.every((p) => p['priceCheck'] == true);

  /// Formatea un precio con dos decimales y coma decimal, con sufijo `€`.
  /// Ejemplo: `8.5` → `'8,50 €'`.
  static String formatPrice(double v) =>
      '${v.toStringAsFixed(2).replaceAll('.', ',')} €';

  /// Precio total de una línea: `unitPrice × qty`.
  static double lineTotal(double unitPrice, int qty) => unitPrice * qty;

  /// En el paso 0, sólo se puede continuar si el usuario ya eligió si hay
  /// daños de embalaje o no (valor distinto de null).
  static bool canContinueStep0(bool? packagingDamaged) =>
      packagingDamaged != null;

  /// Construye la etiqueta de un slot de ubicación combinando código y
  /// denominación, separados por ` - ` cuando ambos están presentes.
  static String slotLabel(Map<dynamic, dynamic> slot) {
    final code = slot['code']?.toString() ?? '';
    final denomination = slot['denominacion']?.toString() ?? '';
    return [code, denomination].where((s) => s.isNotEmpty).join(' - ');
  }

  /// Convierte un producto crudo de la API (línea de albarán) en el mapa
  /// interno que usa la pantalla para renderizar y enviar datos.
  static Map<String, dynamic> mapProduct(Map<String, dynamic> p) {
    final name =
        p['short_desc']?.toString() ?? p['name']?.toString() ?? '';
    final qty =
        double.tryParse('${p['quantity_validated'] ?? p['quantity'] ?? 0}')
                ?.toInt() ??
            0;
    final price = double.tryParse(
            '${p['unit_price'] ?? p['price'] ?? p['precio_unitario'] ?? p['precio'] ?? 0}') ??
        0.0;
    final code = p['sku_code']?.toString() ??
        p['code_sku']?.toString() ??
        p['code']?.toString() ??
        '';
    return {
      'productoId': p['id'],
      'descripcion': name,
      'nameProduct': name,
      'codigoArticulo': code,
      'cantidad': qty,
      'quantityValidated': qty,
      'unidadMedida': p['unit_measure']?.toString() ?? 'unidad',
      'precioUnitario': price,
      'albaranCheck': false,
      'priceCheck': false,
      'article_id': p['article_id'] ?? p['id'],
    };
  }

  /// Calcula el importe total de un carrito de productos.
  static double totalImporte(List<Map<String, dynamic>> products) {
    return products.fold(0.0, (sum, p) {
      final price = double.tryParse(
              '${p['unit_price'] ?? p['price'] ?? p['precio_unitario'] ?? p['precio'] ?? 0}') ??
          0.0;
      final qty =
          double.tryParse('${p['quantity_validated'] ?? p['quantity'] ?? 0}') ??
              0;
      return sum + price * qty;
    });
  }
}
