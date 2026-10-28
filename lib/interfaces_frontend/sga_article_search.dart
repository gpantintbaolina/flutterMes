class ArticleCategory {
  final int id;
  final String name;
  ArticleCategory({required this.id, required this.name});
  factory ArticleCategory.fromJson(Map<String, dynamic> json) =>
      ArticleCategory(
          id: json['id'] as int, name: json['name']?.toString() ?? '');
}

class ArticleBrand {
  final int id;
  final String name;
  ArticleBrand({required this.id, required this.name});
  factory ArticleBrand.fromJson(Map<String, dynamic> json) =>
      ArticleBrand(id: json['id'] as int, name: json['name']?.toString() ?? '');
}

class ArticleWarehouseStock {
  final int warehouseId;
  final String? warehouseName;
  final int stockQuantity;
  ArticleWarehouseStock({
    required this.warehouseId,
    this.warehouseName,
    required this.stockQuantity,
  });
  factory ArticleWarehouseStock.fromJson(Map<String, dynamic> json) =>
      ArticleWarehouseStock(
        warehouseId: (json['warehouse_id'] as num).toInt(),
        warehouseName: json['warehouse_name']?.toString(),
        stockQuantity: (json['stock_quantity'] as num).toInt(),
      );
}

/// Una ubicación (slot) con stock del artículo: dónde está físicamente.
class ArticleSlotStock {
  final int slotId;
  final String? slotCode;
  final String? slotDenominacion;
  final String? costCenter;
  final String? warehouseName;
  final String? dependencyName;
  final num quantity;
  ArticleSlotStock({
    required this.slotId,
    this.slotCode,
    this.slotDenominacion,
    this.costCenter,
    this.warehouseName,
    this.dependencyName,
    required this.quantity,
  });
  factory ArticleSlotStock.fromJson(Map<String, dynamic> json) =>
      ArticleSlotStock(
        slotId: (json['slot_id'] as num).toInt(),
        slotCode: json['slot_code']?.toString(),
        slotDenominacion: json['slot_denominacion']?.toString(),
        costCenter: json['cost_center']?.toString(),
        warehouseName: json['warehouse_name']?.toString(),
        dependencyName: json['dependency_name']?.toString(),
        quantity: (json['quantity'] as num?) ?? 0,
      );
}

class ArticleSearchProvider {
  final int id;
  final String businessName;
  final String? cifNif;
  ArticleSearchProvider(
      {required this.id, required this.businessName, this.cifNif});
  factory ArticleSearchProvider.fromJson(Map<String, dynamic> json) =>
      ArticleSearchProvider(
        id: (json['id'] as num).toInt(),
        businessName: json['business_name']?.toString() ?? '',
        cifNif: json['cif_nif']?.toString(),
      );
}

class SgaArticle {
  final int id;
  final String? skuCode;
  final String shortDesc;
  final String status;
  final int? minStock;
  final ArticleCategory? category;
  final ArticleBrand? brand;

  SgaArticle({
    required this.id,
    this.skuCode,
    required this.shortDesc,
    required this.status,
    this.minStock,
    this.category,
    this.brand,
  });

  factory SgaArticle.fromJson(Map<String, dynamic> json) => SgaArticle(
        id: (json['id'] as num).toInt(),
        skuCode: json['sku_code']?.toString(),
        shortDesc: json['short_desc']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        minStock: json['min_stock'] != null
            ? (json['min_stock'] as num).toInt()
            : null,
        category: json['category'] != null
            ? ArticleCategory.fromJson(json['category'] as Map<String, dynamic>)
            : null,
        brand: json['brand'] != null
            ? ArticleBrand.fromJson(json['brand'] as Map<String, dynamic>)
            : null,
      );
}

class ArticleSearchResult {
  final SgaArticle article;
  final String matchType;
  final ArticleSearchProvider? provider;
  final List<ArticleWarehouseStock> warehouseStocks;
  final List<ArticleSlotStock> slotStocks;

  ArticleSearchResult({
    required this.article,
    required this.matchType,
    this.provider,
    required this.warehouseStocks,
    this.slotStocks = const [],
  });

  factory ArticleSearchResult.fromJson(Map<String, dynamic> json) =>
      ArticleSearchResult(
        article: SgaArticle.fromJson(json['article'] as Map<String, dynamic>),
        matchType: json['match_type']?.toString() ?? '',
        provider: json['provider'] != null
            ? ArticleSearchProvider.fromJson(
                json['provider'] as Map<String, dynamic>)
            : null,
        warehouseStocks: (json['warehouse_stocks'] as List? ?? [])
            .map((s) =>
                ArticleWarehouseStock.fromJson(s as Map<String, dynamic>))
            .toList(),
        // Backends anteriores no lo envían: lista vacía.
        slotStocks: (json['slot_stocks'] as List? ?? [])
            .map((s) => ArticleSlotStock.fromJson(s as Map<String, dynamic>))
            .toList(),
      );
}
