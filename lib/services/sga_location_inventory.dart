/// Inventario de ubicación tras un rechazo de SAP en picking (consumo interno y
/// consumo inmediato).
///
/// Si SAP rechaza una línea, lo habitual es que el stock del hueco no cuadre.
/// Se ofrece al operario inventariar en el momento SOLO los artículos rechazados,
/// cada uno en el hueco de su línea, sin orden de inventario previa (como el inventario automático de
/// `inventory-schedule`). Se reutiliza [MinStockInventorySheet] en modo
/// ubicación: lo que se declare distinto del sistema va a
/// `inventory/update-stock`, que crea una solicitud de ajuste de stock
/// pendiente de revisión (`sga2/stock-adjustment-requests`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/min_stock_inventory_sheet.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaLocationInventory {
  SgaLocationInventory._();

  /// Huecos (sin repetir, en orden) de las líneas rechazadas que traen `slot_id`.
  static List<int> slotIdsFromFailedLines(Iterable<dynamic> failedLines) {
    final ids = <int>[];
    for (final fl in failedLines) {
      if (fl is! Map) continue;
      final id = int.tryParse(fl['slot_id']?.toString() ?? '');
      if (id != null && !ids.contains(id)) ids.add(id);
    }
    return ids;
  }

  /// Parejas `articulo|hueco` de las líneas rechazadas: lo único que se
  /// inventaría. Vacío si ninguna línea trae artículo y hueco.
  static Set<String> rejectedPairs(Iterable<dynamic> failedLines) {
    final pairs = <String>{};
    for (final fl in failedLines) {
      if (fl is! Map) continue;
      final a = int.tryParse(fl['article_id']?.toString() ?? '');
      final s = int.tryParse(fl['slot_id']?.toString() ?? '');
      if (a != null && s != null) pairs.add('$a|$s');
    }
    return pairs;
  }

  /// ¿Se puede ofrecer el inventario? Hace falta almacén y al menos un hueco.
  static bool canOffer(dynamic warehouseId, Iterable<dynamic> failedLines) =>
      warehouseId != null && slotIdsFromFailedLines(failedLines).isNotEmpty;

  /// Filas de stock (`location/slots/stock/list`) → items de
  /// [MinStockInventorySheet], uno por artículo con sus huecos. Con [onlyPairs]
  /// (`articulo|hueco`) solo entran esas parejas: los artículos con incidencia.
  /// Los artículos rechazados por SAP van primero.
  static List<Map<String, dynamic>> buildItems(
    Iterable<dynamic> stockRows, {
    required dynamic warehouseId,
    Set<int> rejectedArticleIds = const {},
    Set<String>? onlyPairs,
  }) {
    final byArticle = <int, Map<String, dynamic>>{};
    for (final row in stockRows) {
      if (row is! Map) continue;
      final articleId = int.tryParse(row['article_id']?.toString() ?? '');
      final slotId = int.tryParse(row['slot_id']?.toString() ?? '');
      if (articleId == null || slotId == null) continue;
      if (onlyPairs != null && !onlyPairs.contains('$articleId|$slotId')) {
        continue;
      }
      final article = row['article'] is Map ? row['article'] as Map : const {};
      final slot = row['slot'] is Map ? row['slot'] as Map : const {};
      final qty = double.tryParse(row['quantity']?.toString() ?? '') ?? 0.0;

      final item = byArticle.putIfAbsent(
        articleId,
        () => {
          'articleId': articleId,
          'name': article['short_desc']?.toString() ?? 'Artículo #$articleId',
          'code': _skuNoZeros(article['sku_code']),
          'systemQty': 0.0,
          'warehouseId': warehouseId,
          'slots': <Map<String, dynamic>>[],
        },
      );
      item['systemQty'] = (item['systemQty'] as double) + qty;
      (item['slots'] as List<Map<String, dynamic>>).add({
        'slotId': slotId,
        'slotCode': slot['code']?.toString() ?? '#$slotId',
        'stockQty': qty,
      });
    }

    final items = byArticle.values.toList();
    items.sort((a, b) {
      final ra = rejectedArticleIds.contains(a['articleId']) ? 0 : 1;
      final rb = rejectedArticleIds.contains(b['articleId']) ? 0 : 1;
      if (ra != rb) return ra - rb;
      return (a['name'] as String).compareTo(b['name'] as String);
    });
    return items;
  }

  static String _skuNoZeros(dynamic sku) {
    final s = sku?.toString() ?? '';
    final trimmed = s.replaceFirst(RegExp(r'^0+'), '');
    return trimmed.isEmpty ? s : trimmed;
  }

  /// Carga el stock de los huecos rechazados y abre la hoja de inventario.
  /// Devuelve `true` si se guardó, `false` si se cerró sin guardar y `null`
  /// si no había nada que inventariar.
  static Future<bool?> openForFailedLines(
    BuildContext context, {
    required dynamic warehouseId,
    required Iterable<dynamic> failedLines,
  }) async {
    final slotIds = slotIdsFromFailedLines(failedLines);
    if (warehouseId == null || slotIds.isEmpty) return null;

    final rejectedArticleIds = failedLines
        .whereType<Map>()
        .map((fl) => int.tryParse(fl['article_id']?.toString() ?? ''))
        .whereType<int>()
        .toSet();

    final rows = <dynamic>[];
    try {
      for (final slotId in slotIds) {
        final res = await GetHttpClientCustom().getDio(
          context: context,
          // only_with_stock=0: el artículo rechazado puede haberse quedado a 0
          // en el hueco y aun así hay que inventariarlo.
          urlPath: 'api/v1/sga/location/slots/stock/list?slot_id=$slotId'
              '&paginate=200&only_with_stock=0',
          loader: true,
        );
        rows.addAll(_rowsFrom(res));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudo cargar el stock de la ubicación'),
        );
      }
      return null;
    }
    if (!context.mounted) return null;

    // Solo los artículos con incidencia, cada uno en el hueco de su línea. Si
    // ninguna línea trajera artículo, se inventaría el hueco completo.
    final pairs = rejectedPairs(failedLines);
    final items = buildItems(rows,
        warehouseId: warehouseId,
        rejectedArticleIds: rejectedArticleIds,
        onlyPairs: pairs.isEmpty ? null : pairs);
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        snackBarFinalError('La ubicación no tiene stock que inventariar'),
      );
      return null;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MinStockInventorySheet(
        items: items,
        title: 'Inventario de ubicación',
        locationMode: true,
      ),
    );
    return saved ?? false;
  }

  /// `{data: {data: [...]}}` (paginado) o `{data: [...]}` → lista de filas.
  static List<dynamic> _rowsFrom(dynamic res) {
    dynamic data = res is Map ? res['data'] : res;
    if (data is Map) data = data['data'];
    return data is List ? data : const [];
  }
}
