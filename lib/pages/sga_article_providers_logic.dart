/// Lógica pura del flujo "Proveedores del artículo" que se abre desde cada
/// línea de [SgaReceptionDistributionList] ([SgaArticleProvidersSheet]).
///
/// Dos tipos de proveedor (`source`), con endpoints que no se pueden mezclar:
/// - `sap`: proveedor traído de SAP. Admite códigos, **no** fotos.
/// - `sga`: proveedor interno del SGA. Admite códigos y fotos.
///
/// Los códigos y las fotos cuelgan del `pivot_id` (la relación
/// artículo–proveedor), no del `provider_id`.
library;

class SgaArticleProvidersLogic {
  SgaArticleProvidersLogic._();

  static const String sourceSap = 'sap';
  static const String sourceSga = 'sga';

  /// Id del artículo de una línea de recepción (`article_id` o
  /// `article.id`).
  static dynamic articleId(Map<String, dynamic> line) {
    final direct = line['article_id'];
    if (direct != null) return direct;
    final article = line['article'];
    return article is Map ? article['id'] : null;
  }

  /// Normaliza un payload que puede venir como lista plana o envuelto en
  /// `{"data": [...]}`.
  static List<Map<String, dynamic>> parseList(dynamic raw) {
    final list = raw is List
        ? raw
        : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Proveedores de SAP en la respuesta de la búsqueda:
  /// `{"data": {"proveedores": [...]}}` (o ya desenvuelto).
  static List<Map<String, dynamic>> parseSapProviders(dynamic raw) {
    dynamic data = raw is Map && raw['data'] != null ? raw['data'] : raw;
    if (data is Map) data = data['proveedores'];
    return parseList(data);
  }

  static bool supportsPhotos(String? source) => source == sourceSga;

  static String sourceLabel(String? source) =>
      source == sourceSap ? 'SAP' : 'SGA';

  // ── Endpoints ─────────────────────────────────────────────────────────

  /// `_` con la marca de tiempo evita que la lista se resuelva desde caché
  /// tras una subida (la foto recién subida no aparecería).
  static String _noCache(String url, int nowMs) =>
      '$url${url.contains('?') ? '&' : '?'}_=$nowMs';

  static String providersUrl(dynamic articleId, {int? nowMs}) {
    final base = 'api/v1/sga/articles/$articleId/providers';
    return nowMs == null ? base : _noCache(base, nowMs);
  }

  static String detachProviderUrl(dynamic articleId, dynamic providerId) =>
      'api/v1/sga/articles/$articleId/providers/$providerId';

  static String referenceImagesUrl(dynamic articleId, {int? nowMs}) {
    final base = 'api/v1/sga/articles/$articleId/reference-images';
    return nowMs == null ? base : _noCache(base, nowMs);
  }

  static String deleteReferenceImageUrl(dynamic id) =>
      'api/v1/sga/articles/reference-images/$id';

  static const String sgaProvidersListUrl =
      'api/v1/sga/providers/sga/list?available=true';
  static const String sapProvidersSearchUrl =
      'api/v1/sga/articles/transfers/sap/providers';
  static const String sapProvidersSaveUrl =
      'api/v1/sga/articles/transfers/sap/providers/save';
  static const String sgaProviderPhotosUrl =
      'api/v1/sga/articles/sga-provider-photos';

  /// Endpoint de alta de códigos según el `source` del pivote. Mandar un
  /// `pivot_id` al endpoint del otro tipo devuelve 422.
  static String codesUrl(String? source) => source == sourceSap
      ? 'api/v1/sga/articles/provider-codes'
      : 'api/v1/sga/articles/sga-provider-codes';

  static String deleteCodeUrl(String? source, dynamic codeId) =>
      '${codesUrl(source)}/$codeId';

  static String deleteSgaProviderPhotoUrl(dynamic id) =>
      '$sgaProviderPhotosUrl/$id';

  // ── Payloads ──────────────────────────────────────────────────────────

  static Map<String, dynamic> buildAssociatePayload({
    required String source,
    required dynamic providerId,
  }) =>
      {'source': source, 'provider_id': providerId};

  /// Body de la búsqueda en SAP; los campos vacíos se omiten.
  static Map<String, dynamic> buildSapSearchPayload({
    String? nombre,
    String? nif,
  }) {
    final payload = <String, dynamic>{};
    final n = nombre?.trim() ?? '';
    final f = nif?.trim() ?? '';
    if (n.isNotEmpty) payload['nombre'] = n;
    if (f.isNotEmpty) payload['nif'] = f;
    return payload;
  }

  /// Valida el texto del código antes de subirlo (el servidor lo exige).
  static String? validateCode(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Introduce el código';
    if (v.length > 500) return 'Máximo 500 caracteres';
    return null;
  }

  // ── Imágenes ──────────────────────────────────────────────────────────

  /// `picture_url` / `path` llegan relativos al dominio del tenant. Si ya
  /// empiezan por `http` se usan tal cual. [tenantBase] debe terminar en `/`.
  static String? resolveImageUrl(dynamic path, String tenantBase) {
    if (path is! String) return null;
    final p = path.trim();
    if (p.isEmpty) return null;
    if (p.startsWith('http')) return p;
    return tenantBase + (p.startsWith('/') ? p.substring(1) : p);
  }
}
