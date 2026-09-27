import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/min_stock_inventory_sheet.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Una fila de stock que se va a sacar de un slot (línea de picking, stock
/// seleccionado en crossdocking, línea de consumo...). Cada pantalla traduce
/// sus datos a esta forma y [SgaMinStockInventory] hace el resto.
class SgaMinStockEntry {
  final dynamic articleId;
  final String name;
  final String code;
  final num? minStock;
  final dynamic slotId;
  final String slotCode;
  final double stockQty;
  final double selectedQty;

  const SgaMinStockEntry({
    required this.articleId,
    required this.name,
    required this.code,
    required this.minStock,
    required this.slotId,
    required this.slotCode,
    required this.stockQty,
    required this.selectedQty,
  });
}

/// Inventario forzado por stock mínimo (SGA).
///
/// Al sacar stock, si un artículo está pendiente de inventario en el almacén
/// (`inventory/due`) y lo que queda queda en o por debajo de su `min_stock`,
/// se abre [MinStockInventorySheet] para que el operario lo cuente.
class SgaMinStockInventory {
  /// `inventory/due` devuelve filas de `sga_article_warehouse_inventory`: su
  /// `id` es el de esa fila, el artículo va en `article_id`.
  static Set<dynamic> parseDueArticleIds(dynamic res) {
    final List data = (res is Map && res['data'] is List) ? res['data'] : [];
    return data.map((e) => (e as Map)['article_id'] ?? e['id']).toSet();
  }

  static Future<Set<dynamic>> fetchDueArticleIds(
      BuildContext context, dynamic warehouseId) async {
    if (warehouseId == null) return {};
    final res = await GetHttpClientCustom().getDio(
      context: context,
      urlPath: 'api/v1/sga/inventory/due?warehouse_id=$warehouseId',
      loader: false,
    );
    return parseDueArticleIds(res);
  }

  /// Agrupa [entries] por artículo y devuelve, con el formato de
  /// [MinStockInventorySheet.items], los pendientes de inventario cuyo stock
  /// restante queda en o por debajo del mínimo.
  static List<Map<String, dynamic>> belowMinItems({
    required Iterable<SgaMinStockEntry> entries,
    required Set<dynamic> dueArticleIds,
    required dynamic warehouseId,
  }) {
    if (dueArticleIds.isEmpty) return [];
    final Map<dynamic, Map<String, dynamic>> byArticle = {};
    for (final e in entries) {
      if (!dueArticleIds.contains(e.articleId)) continue;
      final item = byArticle.putIfAbsent(
        e.articleId,
        () => {
          'articleId': e.articleId,
          'name': e.name,
          'code': e.code,
          'systemQty': 0.0,
          'remainingQty': 0.0,
          'minStock': e.minStock,
          'warehouseId': warehouseId,
          'slots': <Map<String, dynamic>>[],
        },
      );
      item['minStock'] ??= e.minStock;
      item['systemQty'] = (item['systemQty'] as double) + e.stockQty;
      item['remainingQty'] =
          (item['remainingQty'] as double) + (e.stockQty - e.selectedQty);
      (item['slots'] as List<Map<String, dynamic>>).add({
        'slotCode': e.slotCode,
        'slotId': e.slotId,
        'stockQty': e.stockQty,
        'selectedQty': e.selectedQty,
      });
    }
    return byArticle.values.where((e) {
      final min = e['minStock'] as num?;
      if (min == null) return false;
      return (e['remainingQty'] as double) <= min.toDouble();
    }).toList();
  }

  /// Abre la hoja de inventario si hay artículos que lo requieren.
  /// Devuelve `null` si no se mostró, o si se guardó el inventario (`true`/`false`).
  static Future<bool?> promptIfNeeded(
    BuildContext context, {
    required Iterable<SgaMinStockEntry> entries,
    required Set<dynamic> dueArticleIds,
    required dynamic warehouseId,
  }) async {
    final items = belowMinItems(
      entries: entries,
      dueArticleIds: dueArticleIds,
      warehouseId: warehouseId,
    );
    if (items.isEmpty) return null;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MinStockInventorySheet(items: items),
    );
    return saved ?? false;
  }
}
