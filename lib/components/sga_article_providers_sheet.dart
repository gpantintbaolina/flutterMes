/// Bottom sheet "Proveedores del artículo", abierto desde cada línea de
/// [SgaReceptionDistributionList].
///
/// Replica `SgaArticleProvidersDialog.vue` del backoffice: asociar
/// proveedores (internos SGA y de SAP) al artículo, dar de alta un proveedor
/// SGA nuevo, colgar de cada uno sus códigos QR/barras (texto + foto de la
/// etiqueta) y subir fotos, tanto de cada proveedor (SGA y SAP) como de
/// referencia del artículo.
///
/// La lógica sin widgets vive en [SgaArticleProvidersLogic].
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/hooks/is_json.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/pages/sga_article_providers_logic.dart';
import 'package:flutter_application_1/pages/sga_reception_distribution_logic.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

typedef _L = SgaArticleProvidersLogic;

/// Decodifica el cuerpo (String) de un `Response` de Dio.
dynamic _decode(dynamic res) {
  if (res is Response) {
    final data = res.data;
    return data is String ? isJSON(data) : data;
  }
  return res;
}

/// Mensaje legible de un error de la API (422 con `{errors: {campo: [..]}}`,
/// `{errors: "..."}`) o de cualquier otra excepción.
String _errorText(Object e) {
  if (e is DioException) {
    final decoded = isJSON(e.message ?? '');
    if (decoded != null) {
      return SgaReceptionDistributionLogic.extractErrorMessage(decoded);
    }
    return e.message ?? 'Error desconocido';
  }
  return e.toString();
}

/// Pide al usuario el origen de la foto (cámara o galería).
Future<File?> _pickImage(BuildContext context) async {
  final source = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Hacer foto'),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  return source == 'camera' ? imageCamera() : imageGallery();
}

Future<bool> _confirm(BuildContext context, String title, String body) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  return ok == true;
}

class SgaArticleProvidersSheet extends StatefulWidget {
  final Map<String, dynamic> line;

  const SgaArticleProvidersSheet({super.key, required this.line});

  static Future<void> show(BuildContext context, Map<String, dynamic> line) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaArticleProvidersSheet(line: line),
    );
  }

  @override
  State<SgaArticleProvidersSheet> createState() =>
      _SgaArticleProvidersSheetState();
}

class _SgaArticleProvidersSheetState extends State<SgaArticleProvidersSheet> {
  late final dynamic _articleId = _L.articleId(widget.line);
  bool _loading = false;
  List<Map<String, dynamic>> _providers = [];
  List<Map<String, dynamic>> _referenceImages = [];

  /// Fotos elegidas que aún se están subiendo, por clave de galería
  /// (`ref` o `pivot_<id>`): se pintan al instante desde el fichero local.
  final Map<String, List<File>> _pendingUploads = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  String get _tenantBase => urlDoc(url: '', context: context);

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        error ? snackBarFinalError(msg) : snackBarFinalSuccessful(msg));
  }

  Future<void> _reload() async {
    if (_articleId == null) return;
    setState(() => _loading = true);
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      final Future<dynamic> providersReq = GetHttpClientCustom().getDio(
        context: context,
        urlPath: _L.providersUrl(_articleId, nowMs: now),
        loader: false,
      );
      final Future<dynamic> imagesReq = GetHttpClientCustom().getDio(
        context: context,
        urlPath: _L.referenceImagesUrl(_articleId, nowMs: now),
        loader: false,
      );
      final results = await Future.wait([providersReq, imagesReq]);
      if (!mounted) return;
      setState(() {
        _providers = _L.parseList(results[0]);
        _referenceImages = _L.parseList(results[1]);
      });
    } catch (e) {
      _snack('Error al cargar proveedores: ${_errorText(e)}', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Asociar / desasociar ──────────────────────────────────────────────

  Future<void> _associate(String source, dynamic providerId) async {
    await GetHttpClientCustom().postJsonDio(
      context: context,
      urlPath: _L.providersUrl(_articleId),
      jsonData:
          _L.buildAssociatePayload(source: source, providerId: providerId),
    );
  }

  Future<void> _associateSga() async {
    final associated = _providers
        .where((p) => p['source'] == _L.sourceSga)
        .map((p) => p['provider_id'])
        .toSet();
    final provider = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _SgaProviderPickerDialog(associatedIds: associated),
    );
    if (provider == null || !mounted) return;
    try {
      await _associate(_L.sourceSga, provider['id']);
      await _reload();
      _snack('Proveedor asociado');
    } catch (e) {
      _snack(_errorText(e), error: true);
    }
  }

  Future<void> _associateSap() async {
    final sapProvider = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _SapProviderSearchDialog(),
    );
    if (sapProvider == null || !mounted) return;
    try {
      // 1) Crear (o recuperar por LIFNR) el proveedor local.
      final saved = _decode(await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: _L.sapProvidersSaveUrl,
        jsonData: sapProvider,
      ));
      final providerId =
          saved is Map && saved['data'] is Map ? saved['data']['id'] : null;
      if (providerId == null) throw 'No se pudo guardar el proveedor de SAP';
      if (!mounted) return;
      // 2) Asociarlo al artículo.
      await _associate(_L.sourceSap, providerId);
      await _reload();
      _snack('Proveedor asociado');
    } catch (e) {
      _snack(_errorText(e), error: true);
    }
  }

  Future<void> _detach(Map<String, dynamic> provider) async {
    final ok = await _confirm(
      context,
      'Desasociar proveedor',
      'Se eliminarán también sus códigos y fotos de '
          '"${provider['business_name'] ?? ''}".',
    );
    if (!ok || !mounted) return;
    try {
      await GetHttpClientCustom().deleteDio(
        context: context,
        urlPath: _L.detachProviderUrl(_articleId, provider['provider_id']),
        jsonData: {'source': provider['source']},
      );
      await _reload();
      _snack('Proveedor desasociado');
    } catch (e) {
      _snack(_errorText(e), error: true);
    }
  }

  // ── Códigos ───────────────────────────────────────────────────────────

  Future<void> _addCode(Map<String, dynamic> provider) async {
    final result = await showDialog<_CodeDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AddCodeDialog(),
    );
    if (result == null || !mounted) return;
    try {
      final formData = FormData.fromMap({
        'pivot_id': provider['pivot_id'],
        'code_string': result.code,
        'image': await addOneFile(file: result.image),
      });
      if (!mounted) return;
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: _L.codesUrl(provider['source']?.toString()),
        jsonData: formData,
      );
      // Refrescar antes del aviso: lo que ve el usuario ya es el estado real.
      await _reload();
      _snack('Código registrado');
    } catch (e) {
      _snack(_errorText(e), error: true);
    }
  }

  Future<void> _deleteCode(
      Map<String, dynamic> provider, Map<String, dynamic> code) async {
    final ok = await _confirm(context, 'Eliminar código',
        '¿Eliminar el código "${code['code_string'] ?? ''}"?');
    if (!ok || !mounted) return;
    try {
      await GetHttpClientCustom().deleteDio(
        context: context,
        urlPath: _L.deleteCodeUrl(provider['source']?.toString(), code['id']),
      );
      await _reload();
      _snack('Código eliminado');
    } catch (e) {
      _snack(_errorText(e), error: true);
    }
  }

  // ── Fotos ─────────────────────────────────────────────────────────────

  /// Sube una foto mostrando la miniatura local al instante; la quita de
  /// pendientes cuando la lista ya se ha recargado del servidor.
  Future<void> _uploadPhoto({
    required String galleryKey,
    required String urlPath,
    Map<String, dynamic> extraFields = const {},
  }) async {
    final file = await _pickImage(context);
    if (file == null || !mounted) return;
    setState(() => (_pendingUploads[galleryKey] ??= []).add(file));
    try {
      final formData = FormData.fromMap({
        ...extraFields,
        'image': await addOneFile(file: file),
      });
      if (!mounted) return;
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: urlPath,
        jsonData: formData,
        loader: false,
      );
      await _reload();
      _snack('Foto subida');
    } catch (e) {
      _snack(_errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _pendingUploads[galleryKey]?.remove(file));
    }
  }

  Future<void> _deletePhoto(String urlPath) async {
    final ok = await _confirm(context, 'Eliminar foto', '¿Eliminar esta foto?');
    if (!ok || !mounted) return;
    try {
      await GetHttpClientCustom().deleteDio(context: context, urlPath: urlPath);
      await _reload();
      _snack('Foto eliminada');
    } catch (e) {
      _snack(_errorText(e), error: true);
    }
  }

  Future<void> _setMainPhoto(Map<String, dynamic> photo) async {
    try {
      await GetHttpClientCustom().patchUrlDio(
        context: context,
        urlPath: _L.mainReferenceImageUrl(photo['id']),
        jsonData: {},
      );
      await _reload();
      _snack('Foto principal actualizada');
    } catch (e) {
      _snack(_errorText(e), error: true);
    }
  }

  void _openImage(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── UI ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final sku = widget.line['sku_code']?.toString() ?? '';
    final desc = widget.line['short_desc']?.toString() ?? '';

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.9,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 8, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
            child: Row(
              children: [
                Icon(Icons.local_shipping_outlined, color: primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Proveedores del artículo',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: primary)),
                      if (sku.isNotEmpty || desc.isNotEmpty)
                        Text(
                          [sku, desc].where((s) => s.isNotEmpty).join(' · '),
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          const Divider(height: 1),
          Expanded(
            child: _articleId == null
                ? const Center(
                    child: Text('La línea no tiene artículo asociado',
                        style: TextStyle(color: Colors.grey)))
                : RefreshIndicator(
                    onRefresh: _reload,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _associateSga,
                                icon:
                                    const Icon(Icons.store_outlined, size: 16),
                                label: const Text('Proveedor SGA'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _associateSap,
                                icon: const Icon(Icons.cloud_download_outlined,
                                    size: 16),
                                label: const Text('Proveedor SAP'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _sectionTitle('Fotos del artículo'),
                        _PhotoStrip(
                          photos: _referenceImages,
                          pending: _pendingUploads['ref'] ?? const [],
                          tenantBase: _tenantBase,
                          onTap: _openImage,
                          onAdd: () => _uploadPhoto(
                            galleryKey: 'ref',
                            urlPath: _L.referenceImagesUrl(_articleId),
                          ),
                          onDelete: (p) =>
                              _deletePhoto(_L.deleteReferenceImageUrl(p['id'])),
                          onSetMain: _setMainPhoto,
                        ),
                        const SizedBox(height: 16),
                        _sectionTitle('Proveedores (${_providers.length})'),
                        if (!_loading && _providers.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: Text('Sin proveedores asociados',
                                  style: TextStyle(color: Colors.grey)),
                            ),
                          ),
                        ..._providers.map(_buildProviderCard),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade700)),
      );

  Widget _buildProviderCard(Map<String, dynamic> provider) {
    final primary = Theme.of(context).colorScheme.primary;
    final source = provider['source']?.toString();
    final isSap = source == _L.sourceSap;
    final codes = _L.parseList(provider['codes']);
    final photos = _L.parseList(provider['photos']);
    final galleryKey = 'pivot_${provider['pivot_id']}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSap ? Colors.orange.shade50 : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                      color: isSap
                          ? Colors.orange.shade200
                          : Colors.blue.shade200),
                ),
                child: Text(_L.sourceLabel(source),
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isSap
                            ? Colors.orange.shade800
                            : Colors.blue.shade700)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(provider['business_name']?.toString() ?? '',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: 'Desasociar',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.link_off, color: Colors.red.shade400),
                onPressed: () => _detach(provider),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Códigos (${codes.length})',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          const SizedBox(height: 4),
          ...codes.map((code) {
            final url = _L.resolveImageUrl(code['picture_url'], _tenantBase);
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: _Thumb(
                url: url,
                size: 40,
                onTap: url == null ? null : () => _openImage(url),
              ),
              title: Text(code['code_string']?.toString() ?? '',
                  style: const TextStyle(fontFamily: 'monospace')),
              trailing: IconButton(
                icon: Icon(Icons.delete_outline, color: Colors.red.shade300),
                onPressed: () => _deleteCode(provider, code),
              ),
            );
          }),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _addCode(provider),
              icon: const Icon(Icons.qr_code_scanner, size: 16),
              label: const Text('Añadir código'),
              style: TextButton.styleFrom(foregroundColor: primary),
            ),
          ),
          if (_L.supportsPhotos(source)) ...[
            const SizedBox(height: 4),
            Text('Fotos (${photos.length})',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            const SizedBox(height: 6),
            _PhotoStrip(
              photos: photos,
              pending: _pendingUploads[galleryKey] ?? const [],
              tenantBase: _tenantBase,
              onTap: _openImage,
              onAdd: () => _uploadPhoto(
                galleryKey: galleryKey,
                urlPath: _L.providerPhotosUrl(source),
                extraFields: {'pivot_id': provider['pivot_id']},
              ),
              onDelete: (p) =>
                  _deletePhoto(_L.deleteProviderPhotoUrl(source, p['id'])),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Widgets auxiliares ──────────────────────────────────────────────────

class _Thumb extends StatelessWidget {
  final String? url;
  final File? file;
  final double size;
  final VoidCallback? onTap;

  const _Thumb({this.url, this.file, this.size = 72, this.onTap});

  @override
  Widget build(BuildContext context) {
    Widget placeholder(IconData icon) => Container(
          width: size,
          height: size,
          color: Colors.grey.shade200,
          child: Icon(icon, color: Colors.grey, size: size * 0.4),
        );
    final Widget image = file != null
        ? Image.file(file!, width: size, height: size, fit: BoxFit.cover)
        : url != null
            ? Image.network(url!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    placeholder(Icons.broken_image_outlined))
            : placeholder(Icons.image_not_supported_outlined);
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(borderRadius: BorderRadius.circular(6), child: image),
    );
  }
}

/// Fila horizontal de fotos del servidor + las pendientes de subir + botón
/// de añadir.
///
/// Con [onSetMain] (solo fotos del artículo) la principal va primera con una
/// estrella y la pulsación larga ofrece "Marcar como principal" / "Eliminar";
/// sin él, la pulsación larga elimina directamente.
class _PhotoStrip extends StatelessWidget {
  final List<Map<String, dynamic>> photos;
  final List<File> pending;
  final String tenantBase;
  final void Function(String url) onTap;
  final VoidCallback onAdd;
  final void Function(Map<String, dynamic> photo) onDelete;
  final void Function(Map<String, dynamic> photo)? onSetMain;

  const _PhotoStrip({
    required this.photos,
    required this.pending,
    required this.tenantBase,
    required this.onTap,
    required this.onAdd,
    required this.onDelete,
    this.onSetMain,
  });

  Future<void> _showActions(
      BuildContext context, Map<String, dynamic> photo, bool isMain) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isMain)
              ListTile(
                leading: const Icon(Icons.star_outline),
                title: const Text('Marcar como principal'),
                onTap: () => Navigator.pop(ctx, 'main'),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Eliminar'),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == 'main') onSetMain!(photo);
    if (action == 'delete') onDelete(photo);
  }

  @override
  Widget build(BuildContext context) {
    const size = 72.0;
    final main =
        onSetMain == null ? null : SgaArticleProvidersLogic.mainPhoto(photos);
    final ordered =
        main == null ? photos : [main, ...photos.where((p) => p != main)];
    return SizedBox(
      height: size,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          ...ordered.map((p) {
            final url =
                SgaArticleProvidersLogic.resolveImageUrl(p['path'], tenantBase);
            final isMain = identical(p, main);
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onLongPress: () => onSetMain == null
                    ? onDelete(p)
                    : _showActions(context, p, isMain),
                child: Stack(
                  children: [
                    _Thumb(
                      url: url,
                      onTap: url == null ? null : () => onTap(url),
                    ),
                    if (isMain)
                      Positioned(
                        top: 3,
                        right: 3,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.star,
                              size: 14, color: Colors.amber.shade700),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
          ...pending.map((f) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(opacity: 0.6, child: _Thumb(file: f)),
                    const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  ],
                ),
              )),
          InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(6),
              ),
              child:
                  Icon(Icons.add_a_photo_outlined, color: Colors.grey.shade600),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Diálogo: alta de código ─────────────────────────────────────────────

class _CodeDraft {
  final File image;
  final String code;
  const _CodeDraft(this.image, this.code);
}

/// Foto de la etiqueta + texto del código. Al elegir la foto se decodifica
/// con ML Kit y se rellena el campo; si no se puede leer, se avisa y el
/// campo queda editable a mano (la foto se sube igualmente).
class _AddCodeDialog extends StatefulWidget {
  const _AddCodeDialog();

  @override
  State<_AddCodeDialog> createState() => _AddCodeDialogState();
}

class _AddCodeDialogState extends State<_AddCodeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  File? _image;
  bool _decoding = false;
  String? _decodeWarning;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final file = await _pickImage(context);
    if (file == null || !mounted) return;
    setState(() {
      _image = file;
      _decoding = true;
      _decodeWarning = null;
    });
    final scanner = BarcodeScanner();
    try {
      final barcodes =
          await scanner.processImage(InputImage.fromFilePath(file.path));
      final value = barcodes
          .map((b) => b.rawValue ?? '')
          .firstWhere((v) => v.trim().isNotEmpty, orElse: () => '');
      if (!mounted) return;
      if (value.isEmpty) {
        setState(() => _decodeWarning =
            'No se pudo leer el código de la foto. Escríbelo a mano.');
      } else {
        _codeController.text = value;
      }
    } catch (_) {
      if (mounted) {
        setState(() => _decodeWarning =
            'No se pudo leer el código de la foto. Escríbelo a mano.');
      }
    } finally {
      await scanner.close();
      if (mounted) setState(() => _decoding = false);
    }
  }

  void _submit() {
    if (_image == null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, _CodeDraft(_image!, _codeController.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Añadir código'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: _decoding ? null : _pick,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 160,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _image == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo_outlined,
                                size: 36, color: Colors.grey.shade500),
                            const SizedBox(height: 6),
                            Text('Foto de la etiqueta',
                                style: TextStyle(color: Colors.grey.shade600)),
                          ],
                        )
                      : Image.file(_image!, fit: BoxFit.cover),
                ),
              ),
              if (_decoding)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (_decodeWarning != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_decodeWarning!,
                      style: TextStyle(
                          fontSize: 12, color: Colors.orange.shade800)),
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _codeController,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: 'Código',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                ),
                validator: SgaArticleProvidersLogic.validateCode,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        ElevatedButton(
          onPressed: _image == null || _decoding ? null : _submit,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

// ── Diálogo: elegir proveedor interno (SGA) ─────────────────────────────

class _SgaProviderPickerDialog extends StatefulWidget {
  final Set<dynamic> associatedIds;
  const _SgaProviderPickerDialog({required this.associatedIds});

  @override
  State<_SgaProviderPickerDialog> createState() =>
      _SgaProviderPickerDialogState();
}

class _SgaProviderPickerDialogState extends State<_SgaProviderPickerDialog> {
  List<Map<String, dynamic>> _all = [];
  String _filter = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  Future<void> _fetch() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: SgaArticleProvidersLogic.sgaProvidersListUrl,
        loader: false,
      );
      if (mounted)
        setState(() => _all = SgaArticleProvidersLogic.parseList(res));
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _filter.trim().toLowerCase();
    final items = q.isEmpty
        ? _all
        : _all
            .where((p) => (p['business_name']?.toString() ?? '')
                .toLowerCase()
                .contains(q))
            .toList();

    return AlertDialog(
      title: const Text('Proveedor interno (SGA)'),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: Column(
          children: [
            TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Filtrar por nombre',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Text(_error!,
                              style: const TextStyle(color: Colors.red)))
                      : items.isEmpty
                          ? const Center(
                              child: Text('Sin resultados',
                                  style: TextStyle(color: Colors.grey)))
                          : ListView.separated(
                              itemCount: items.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final p = items[i];
                                final already =
                                    widget.associatedIds.contains(p['id']);
                                return ListTile(
                                  dense: true,
                                  enabled: !already,
                                  title: Text(
                                      p['business_name']?.toString() ?? ''),
                                  subtitle: already
                                      ? const Text('Ya asociado')
                                      : null,
                                  onTap: () => Navigator.pop(context, p),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _createNew,
          icon: const Icon(Icons.add_business_outlined, size: 18),
          label: const Text('Nuevo proveedor'),
        ),
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
      ],
    );
  }

  /// Da de alta un proveedor SGA y lo devuelve como elegido, para que se
  /// asocie al artículo en el mismo paso.
  Future<void> _createNew() async {
    final created = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _NewSgaProviderDialog(initialName: _filter.trim()),
    );
    if (created != null && mounted) Navigator.pop(context, created);
  }
}

// ── Diálogo: alta de proveedor interno (SGA) ────────────────────────────

class _NewSgaProviderDialog extends StatefulWidget {
  final String initialName;
  const _NewSgaProviderDialog({this.initialName = ''});

  @override
  State<_NewSgaProviderDialog> createState() => _NewSgaProviderDialogState();
}

class _NewSgaProviderDialogState extends State<_NewSgaProviderDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.initialName);
  final _nifCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nifCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = _decode(await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: SgaArticleProvidersLogic.sgaProviderCreateUrl,
        jsonData: SgaArticleProvidersLogic.buildSgaProviderPayload(
          businessName: _nameCtrl.text,
          cifNif: _nifCtrl.text,
          phone: _phoneCtrl.text,
          email: _emailCtrl.text,
        ),
      ));
      final created = res is Map && res['data'] is Map
          ? Map<String, dynamic>.from(res['data'])
          : null;
      if (created == null || created['id'] == null) {
        throw 'No se pudo crear el proveedor';
      }
      if (mounted) Navigator.pop(context, created);
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nuevo proveedor (SGA)'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: _decoration('Razón social *'),
                textCapitalization: TextCapitalization.words,
                validator: SgaArticleProvidersLogic.validateBusinessName,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nifCtrl,
                decoration: _decoration('CIF / NIF'),
                textCapitalization: TextCapitalization.characters,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phoneCtrl,
                decoration: _decoration('Teléfono'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _emailCtrl,
                decoration: _decoration('Email'),
                keyboardType: TextInputType.emailAddress,
                validator: SgaArticleProvidersLogic.validateOptionalEmail,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar')),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Crear y asociar'),
        ),
      ],
    );
  }
}

// ── Diálogo: buscar proveedor en SAP ────────────────────────────────────

/// Consulta SAP en vivo (tarda). Devuelve el objeto completo del proveedor
/// de SAP elegido, que es lo que espera `…/sap/providers/save`.
class _SapProviderSearchDialog extends StatefulWidget {
  const _SapProviderSearchDialog();

  @override
  State<_SapProviderSearchDialog> createState() =>
      _SapProviderSearchDialogState();
}

class _SapProviderSearchDialogState extends State<_SapProviderSearchDialog> {
  final _nameController = TextEditingController();
  final _nifController = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _searching = false;
  bool _searched = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _nifController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final res = await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: SgaArticleProvidersLogic.sapProvidersSearchUrl,
        jsonData: SgaArticleProvidersLogic.buildSapSearchPayload(
          nombre: _nameController.text,
          nif: _nifController.text,
        ),
        loader: false,
      );
      if (!mounted) return;
      setState(() =>
          _results = SgaArticleProvidersLogic.parseSapProviders(_decode(res)));
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) {
        setState(() {
          _searching = false;
          _searched = true;
        });
      }
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Buscar proveedor en SAP'),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: Column(
          children: [
            TextField(
              controller: _nameController,
              decoration: _decoration('Nombre'),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nifController,
              decoration: _decoration('NIF'),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _searching ? null : _search,
                icon: const Icon(Icons.search, size: 16),
                label: const Text('Buscar'),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _searching
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 8),
                          Text('Consultando SAP…',
                              style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    )
                  : _error != null
                      ? Center(
                          child: Text(_error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.red)))
                      : _results.isEmpty
                          ? Center(
                              child: Text(
                                  _searched
                                      ? 'Sin resultados'
                                      : 'Busca por nombre o NIF',
                                  style: const TextStyle(color: Colors.grey)))
                          : ListView.separated(
                              itemCount: _results.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final p = _results[i];
                                return ListTile(
                                  dense: true,
                                  title: Text(p['NAME1']?.toString() ?? ''),
                                  subtitle: Text([
                                    p['LIFNR']?.toString() ?? '',
                                    p['STCD1']?.toString() ?? '',
                                  ].where((s) => s.isNotEmpty).join(' · ')),
                                  onTap: () => Navigator.pop(context, p),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
      ],
    );
  }
}
