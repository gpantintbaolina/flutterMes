/// Asignación de EPIs (igual que la web, `MesPersonalEpisPersonalRelation.vue`
/// en `personal/episassignment`).
///
/// - Filtro de caducidad: Todos / Próximos 30 días / Caducados.
/// - "Entregas pendientes de firma" (gestores de EPIs).
/// - Acciones según el tenant ([EpisAssignmentVariant]): firma del
///   trabajador (dibujada o por código), firma del responsable (guardada o
///   dibujada), cambiar fecha de entrega, marcar recibido, solicitud por
///   caducidad y ver el documento de entrega.
///
/// Listado con [MesDataTablePage] + `itemBuilder`.
library;

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/epis_picker_sheet.dart';
import 'package:flutter_application_1/components/epis_signature_sheet.dart';
import 'package:flutter_application_1/components/epis_ui.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_frontend/mes_data_table_item_interface.dart';
import 'package:flutter_application_1/pages/epis_management_logic.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class EpisAssigmentListPage extends StatefulWidget {
  const EpisAssigmentListPage({super.key});

  @override
  State<EpisAssigmentListPage> createState() => _EpisAssigmentListPageState();
}

class _EpisAssigmentListPageState extends State<EpisAssigmentListPage> {
  late final SharedPreferencesProvider _prefs;
  late final EpisAssignmentVariant _variant;
  late final bool _isAdmin;
  bool _reload = false;
  String _expiryFilter = '';

  String get _tenantBase => _prefs.tenant;
  int? get _myStaffId => _prefs.user.staffId;

  @override
  void initState() {
    super.initState();
    _prefs = Provider.of<SharedPreferencesProvider>(context, listen: false);
    _variant = EpisAssignmentLogic.variant(_prefs.justTenant);
    _isAdmin = EpisAssignmentLogic.isEpiAdmin(_prefs.user.groups);
  }

  void _refresh() => setState(() => _reload = !_reload);

  // ─── HTTP ───────────────────────────────────────────────────────────────

  /// POST multipart; devuelve `true` si fue bien (y avisa con [ok]).
  Future<bool> _post(String url, Map<String, dynamic> data,
      {required String ok}) async {
    try {
      final res = await GetHttpClientCustom().postDio(
          context: context, urlPath: url, jsonData: FormData.fromMap(data));
      if (!mounted || res == null) return false;
      final body = res.data is Map ? res.data : null;
      final msg = body?['message'] is String && body!['message'].isNotEmpty
          ? body['message'] as String
          : ok;
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(msg));
      _refresh();
      return true;
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalError(EpisRequestLogic.errorFromDio(e)));
      }
      return false;
    }
  }

  MultipartFile _png(Uint8List bytes) =>
      MultipartFile.fromBytes(bytes, filename: 'signature.png');

  // ─── Acciones ───────────────────────────────────────────────────────────

  Future<void> _run(EpisAssignmentAction action, Map a) async {
    final id = a['id'];
    switch (action) {
      case EpisAssignmentAction.workerSign:
        await _workerSign(a);
      case EpisAssignmentAction.responsibleSign:
        await _responsibleSign(a);
      case EpisAssignmentAction.changeDeliveryDate:
        final current = DateTime.tryParse(a['deliver']?.toString() ?? '');
        final date = await showDatePicker(
          context: context,
          initialDate: current ?? DateTime.now(),
          firstDate: DateTime(2015),
          lastDate: DateTime(2100),
          helpText: 'Fecha de entrega',
        );
        if (date == null || !mounted) return;
        await _post('api/v1/personal/epis/assignment/date/$id', {
          '_method': 'PUT',
          'deliver': EpisAssignmentLogic.formatApiDate(date),
        }, ok: 'Fecha de entrega actualizada');
      case EpisAssignmentAction.markReceived:
        final yes = await _confirm('Marcar como recibido',
            '¿Confirmas que el trabajador ha recibido este EPI?');
        if (yes != true || !mounted) return;
        await _post('api/v1/personal/epis/assignment/document/$id',
            {'_method': 'PUT', 'statusId': 6},
            ok: 'Marcado como recibido');
      case EpisAssignmentAction.requestByExpiry:
        final yes = await _confirm('Solicitud por caducidad',
            'Se creará una solicitud de reposición de este EPI.');
        if (yes != true || !mounted) return;
        await _post('api/v1/personal/episRequest/by-expiry',
            {'assignment_id': id},
            ok: 'Solicitud por caducidad creada');
      case EpisAssignmentAction.viewDocument:
        final url = EpisRequestLogic.fileUrl(a['document'], _tenantBase);
        if (url != null) {
          await launchUrl(Uri.parse(url),
              mode: LaunchMode.externalApplication);
        }
    }
  }

  /// Firma del trabajador: dibujada o por código enviado al email
  /// (fisevi solo dibujada, como la web).
  Future<void> _workerSign(Map a) async {
    final method = _variant == EpisAssignmentVariant.fisevi
        ? 'draw'
        : await _choose('Firmar recepción', [
            ('draw', Icons.draw_outlined, 'Firma digital',
                'Firma con el dedo en la pantalla'),
            ('code', Icons.pin_outlined, 'Firma por código',
                'Te enviamos un código a tu correo'),
          ]);
    if (!mounted || method == null) return;
    final id = a['id'];
    if (method == 'draw') {
      final png = await EpisSignatureSheet.show(context,
          title: 'Firma de recepción',
          subtitle: EpisAssignmentLogic.epiName(a));
      if (png == null || !mounted) return;
      await _post('api/v1/personal/epis/assignment/sign/$id',
          {'sign': _png(png)},
          ok: 'Se ha firmado el documento correctamente');
      return;
    }
    // Código por email.
    try {
      await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/personal/epis/assignment/send/otp/$id');
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final code = await _askCode();
    if (code == null || !mounted) return;
    await _post('api/v1/personal/epis/assignment/validate/otp/$id',
        {'code': code},
        ok: 'Firma registrada');
  }

  /// Firma del responsable: la guardada en su perfil o dibujada.
  Future<void> _responsibleSign(Map a) async {
    final method = await _choose('Firmar entrega', [
      ('profile', Icons.badge_outlined, 'Usar firma guardada',
          'La firma de tu perfil de usuario'),
      ('draw', Icons.draw_outlined, 'Dibujar firma',
          'Firma con el dedo en la pantalla'),
    ]);
    if (!mounted || method == null) return;
    final id = a['id'];
    if (method == 'draw') {
      final png = await EpisSignatureSheet.show(context,
          title: 'Firma del responsable',
          subtitle: EpisAssignmentLogic.epiName(a));
      if (png == null || !mounted) return;
      await _post('api/v1/personal/epis/assignment/responsible-sign/$id',
          {'sign': _png(png)},
          ok: 'La entrega ha sido firmada correctamente');
      return;
    }
    String? signatureUrl;
    try {
      final res = await GetHttpClientCustom().getDio(
          context: context, urlPath: 'api/v1/personal/user/signature');
      final data = res is Map && res['data'] is Map ? res['data'] : res;
      signatureUrl = EpisRequestLogic.fileUrl(
          data is Map ? data['signature'] : null, _tenantBase);
    } catch (_) {}
    if (!mounted) return;
    final yes = await _confirmProfileSignature(signatureUrl);
    if (yes != true || !mounted) return;
    await _post(
        'api/v1/personal/epis/assignment/responsible-profile-signature/$id',
        {'_method': 'PUT'},
        ok: 'La entrega ha sido firmada correctamente');
  }

  Future<void> _openPendingReceipts() async {
    dynamic res;
    try {
      res = await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/personal/epis/assignment/report/pending-receipts');
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final rows = EpisRequestLogic.parseList(res);
    final totals = res is Map && res['totals'] is Map ? res['totals'] : {};
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const EpisSheetHeader(
                  title: 'Entregas pendientes de firma',
                  icon: Icons.pending_actions_outlined),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                        'Trabajadores con EPIs ya entregados cuyo recibí '
                        'todavía no ha firmado el trabajador.',
                        style: TextStyle(
                            fontSize: 12.5, color: Colors.grey.shade700)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _stat('Trabajadores', totals['workers']),
                        _stat('Entregas', totals['receipts']),
                        _stat('Líneas', totals['lines']),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('No hay entregas pendientes de firma',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade600)),
                      ),
                    ...rows.map((r) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade200),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text('${r['staff_name'] ?? ''}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                  ),
                                  EpisTagChip(
                                      label:
                                          '${r['pending_lines_count'] ?? 0} líneas',
                                      color: Colors.orange.shade800),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text('${r['epis_pending'] ?? ''}',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700)),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Diálogos ───────────────────────────────────────────────────────────

  Widget _stat(String label, dynamic value) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text('${value ?? 0}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              Text(label,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ],
          ),
        ),
      );

  Future<bool?> _confirm(String title, String text) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirmar')),
          ],
        ),
      );

  /// Hoja de opciones; devuelve la clave elegida.
  Future<String?> _choose(
      String title, List<(String, IconData, String, String)> options) {
    return showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EpisSheetHeader(title: title, icon: Icons.draw_outlined),
            const Divider(height: 1),
            ...options.map((o) => ListTile(
                  leading: Icon(o.$2,
                      color: Theme.of(ctx).colorScheme.primary),
                  title: Text(o.$3),
                  subtitle: Text(o.$4),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(ctx, o.$1),
                )),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<String?> _askCode() {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Firma por código'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Introduce el código que hemos enviado a tu correo electrónico.'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, letterSpacing: 4),
              decoration: InputDecoration(
                hintText: 'Código',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                final c = ctrl.text.trim();
                if (c.isNotEmpty) Navigator.pop(ctx, c);
              },
              child: const Text('Enviar')),
        ],
      ),
    );
  }

  Future<bool?> _confirmProfileSignature(String? url) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Firmar con tu firma guardada?'),
          content: url == null
              ? const EpisNotice(
                  text: 'No tienes firma guardada en tu perfil. Puedes '
                      'añadirla desde tu perfil de usuario o dibujarla.')
              : Container(
                  height: 140,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Image.network(url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const Center(child: Icon(Icons.broken_image))),
                ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: url == null ? null : () => Navigator.pop(ctx, true),
                child: const Text('Firmar')),
          ],
        ),
      );

  // ─── UI ─────────────────────────────────────────────────────────────────

  static const _actionLabels = {
    EpisAssignmentAction.workerSign: (Icons.draw_outlined, 'Firmar recepción'),
    EpisAssignmentAction.responsibleSign: (
      Icons.verified_outlined,
      'Firmar entrega (responsable)'
    ),
    EpisAssignmentAction.changeDeliveryDate: (
      Icons.event_outlined,
      'Cambiar fecha de entrega'
    ),
    EpisAssignmentAction.markReceived: (
      Icons.inventory_outlined,
      'Marcar como recibido'
    ),
    EpisAssignmentAction.requestByExpiry: (
      Icons.update,
      'Solicitud por caducidad'
    ),
    EpisAssignmentAction.viewDocument: (
      Icons.picture_as_pdf_outlined,
      'Ver documento de entrega'
    ),
  };

  List<EpisAssignmentAction> _actionsOf(Map a) => EpisAssignmentLogic.actions(a,
      variant: _variant, myStaffId: _myStaffId);

  Widget _expiryChip(Map a) {
    return switch (EpisAssignmentLogic.expiry(a)) {
      EpisExpiry.expired => EpisTagChip(
          label: 'Caducado',
          icon: Icons.error_outline,
          color: Colors.red.shade700),
      EpisExpiry.soon => EpisTagChip(
          label: 'Caduca pronto',
          icon: Icons.schedule,
          color: Colors.orange.shade800),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _signChip(String label, bool signed) => EpisTagChip(
        label: label,
        icon: signed ? Icons.check : Icons.edit_off_outlined,
        color: signed ? Colors.green.shade700 : Colors.grey.shade600,
      );

  Widget _buildCard(BuildContext context, MesDataTableItemInterface item) {
    final a = item.raw;
    final actions = _actionsOf(a);
    final pendingAction = actions.any((x) =>
        x == EpisAssignmentAction.workerSign ||
        x == EpisAssignmentAction.responsibleSign);
    final worker = EpisAssignmentLogic.workerName(a);
    final caption = TextStyle(fontSize: 12, color: Colors.grey.shade600);
    final hasSign = '${a['sign'] ?? ''}'.isNotEmpty;
    final hasRespSign = '${a['responsible_sign'] ?? ''}'.isNotEmpty;

    return EpisListCard(
      onTap: () => _showDetail(a),
      accent: pendingAction ? Theme.of(context).colorScheme.primary : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EpisThumb(
              url: EpisRequestLogic.fileUrl(
                  EpisAssignmentLogic.epiPhoto(a), _tenantBase),
              size: 56),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('#${a['id']}',
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w600)),
                    const Spacer(),
                    EpisStatusChip(
                        label: EpisAssignmentLogic.statusName(a)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                    '${EpisAssignmentLogic.epiName(a)}  ×${a['quantity'] ?? 1}',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                if (worker.isNotEmpty) Text(worker, style: caption),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (a['deliver'] != null)
                      EpisIconText(
                          icon: Icons.local_shipping_outlined,
                          text: EpisRequestLogic.formatDate(a['deliver'])),
                    if (a['expiration'] != null)
                      EpisIconText(
                          icon: Icons.event_busy_outlined,
                          text: EpisRequestLogic.formatDate(a['expiration'])),
                    _expiryChip(a),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _signChip('Trabajador', hasSign),
                    if (_variant == EpisAssignmentVariant.prl)
                      _signChip('Responsable', hasRespSign),
                    if ('${a['type'] ?? ''}'.isNotEmpty)
                      EpisTagChip(
                          label: '${a['type']}', color: Colors.blueGrey),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showDetail(Map a) {
    final actions = _actionsOf(a);
    final label = TextStyle(fontSize: 12, color: Colors.grey.shade600);
    Widget row(String l, String? v) => (v == null || v.trim().isEmpty)
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l, style: label),
                const SizedBox(height: 2),
                Text(v, style: const TextStyle(fontSize: 14)),
              ],
            ),
          );
    Widget signature(String l, dynamic url) =>
        (url == null || '$url'.isEmpty)
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l, style: label),
                    const SizedBox(height: 4),
                    Container(
                      height: 80,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Image.network('$url',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const Center(child: Icon(Icons.broken_image))),
                    ),
                  ],
                ),
              );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EpisSheetHeader(
                title: 'Asignación #${a['id']}',
                icon: Icons.health_and_safety_outlined,
                trailing:
                    EpisStatusChip(label: EpisAssignmentLogic.statusName(a)),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        EpisThumb(
                            url: EpisRequestLogic.fileUrl(
                                EpisAssignmentLogic.epiPhoto(a), _tenantBase),
                            size: 64),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(EpisAssignmentLogic.epiName(a),
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    row('Trabajador', EpisAssignmentLogic.workerName(a)),
                    row('Cantidad', '${a['quantity'] ?? ''}'),
                    row('Tipo', a['type']?.toString()),
                    row(
                        'Fecha de entrega',
                        a['deliver'] == null
                            ? null
                            : EpisRequestLogic.formatDate(a['deliver'])),
                    row(
                        'Fecha de caducidad',
                        a['expiration'] == null
                            ? null
                            : EpisRequestLogic.formatDate(a['expiration'])),
                    row(
                        'Fecha de recepción',
                        a['receipt_date'] == null
                            ? null
                            : EpisRequestLogic.formatDate(a['receipt_date'])),
                    signature('Firma del trabajador', a['sign_url']),
                    signature('Firma del responsable', a['responsible_sign_url']),
                    if (actions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      ...actions.map((x) {
                        final (icon, text) = _actionLabels[x]!;
                        final primary = x == EpisAssignmentAction.workerSign ||
                            x == EpisAssignmentAction.responsibleSign;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: primary
                              ? EpisPrimaryButton(
                                  label: text,
                                  icon: icon,
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _run(x, a);
                                  })
                              : OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _run(x, a);
                                  },
                                  icon: Icon(icon, size: 18),
                                  label: Text(text),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize:
                                        const Size(double.infinity, 44),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                  ),
                                ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final showExpiry = _prefs.justTenant != 'electricfor';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showExpiry)
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: '', label: Text('Todos')),
                ButtonSegment(
                    value: 'expiring_soon',
                    label: Text('Próx. 30 días'),
                    icon: Icon(Icons.schedule, size: 16)),
                ButtonSegment(
                    value: 'expired',
                    label: Text('Caducados'),
                    icon: Icon(Icons.error_outline, size: 16)),
              ],
              selected: {_expiryFilter},
              onSelectionChanged: (s) =>
                  setState(() => _expiryFilter = s.first),
            ),
          if (_isAdmin) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _openPendingReceipts,
              icon: const Icon(Icons.pending_actions_outlined, size: 18),
              label: const Text('Entregas pendientes de firma'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 42),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Asignación de EPIS',
      urlGet: 'api/v1/personal/epis/assignment/list',
      moreFilters:
          '&down_at=false${EpisAssignmentLogic.expiryQuery(_expiryFilter)}',
      reload: _reload,
      showSearch: false,
      showReloadButton: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      listHeadersWidgets: [_buildHeader()],
      format: (element) => element,
      itemBuilder: _buildCard,
    );
  }
}
