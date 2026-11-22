/// Crear solicitud de EPIs (igual que la web en el portal PRL,
/// `MesPersonalEpisRequestForm.vue` con `type-form="create"`).
///
/// Bloques: puntos disponibles, catálogo de EPIs del puesto, datos de la
/// solicitud (responsable, motivo, foto/observaciones), añadir EPI
/// ([EpisAddEpiCard]) y carrito.
/// Envía `POST api/v1/personal/episRequest` como multipart (como la web).
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/epis_add_epi_card.dart';
import 'package:flutter_application_1/components/epis_picker_sheet.dart';
import 'package:flutter_application_1/components/epis_ui.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class EpisRequestFormPage extends StatefulWidget {
  const EpisRequestFormPage({super.key});

  @override
  State<EpisRequestFormPage> createState() => _EpisRequestFormPageState();
}

class _EpisRequestFormPageState extends State<EpisRequestFormPage> {
  // ── Contexto ──
  late final SharedPreferencesProvider _prefs;
  String get _tenantBase => _prefs.tenant;
  int? get _staffId => _prefs.user.staffId;
  late final bool _responsibleRequired;

  // ── Puntos y catálogo ──
  Map<String, dynamic>? _points;
  bool _loadingPoints = false;
  List<Map<String, dynamic>> _catalog = [];
  bool _loadingCatalog = false;

  // ── Datos de la solicitud ──
  List<Map<String, dynamic>> _responsibles = [];
  bool _loadingResponsibles = false;
  int? _responsibleId;
  int? _defaultResponsibleId;
  String? _motivo;
  XFile? _photo;
  final TextEditingController _obsCtrl = TextEditingController();

  // ── Añadir EPI y carrito ──
  final GlobalKey<EpisAddEpiCardState> _addKey = GlobalKey();
  final List<EpisRequestLine> _lines = [];
  bool _submitting = false;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _prefs = Provider.of<SharedPreferencesProvider>(context, listen: false);
    _responsibleRequired =
        EpisRequestLogic.requiresResponsible(_prefs.justTenant);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchResponsibles();
      _fetchPoints();
      _fetchCatalog();
    });
  }

  @override
  void dispose() {
    _obsCtrl.dispose();
    super.dispose();
  }

  // ─── Carga ──────────────────────────────────────────────────────────────

  Future<dynamic> _get(String url) => GetHttpClientCustom()
      .getDio(context: context, urlPath: url, loader: false);

  Future<void> _fetchResponsibles() async {
    setState(() => _loadingResponsibles = true);
    try {
      final res = await _get('api/v1/personal/staff/epi-admins');
      if (!mounted) return;
      setState(() => _responsibles = EpisRequestLogic.parseList(res));
      // Responsable asignado al trabajador en su ficha.
      if (_staffId != null) {
        final staff = EpisRequestLogic.parseMap(
            await _get('api/v1/personal/staff/$_staffId?skip_compliance=1'));
        final def = EpisRequestLogic.toInt(staff?['epi_responsible_id']);
        if (mounted && def != null) {
          setState(() {
            _defaultResponsibleId = def;
            _responsibleId ??= def;
          });
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingResponsibles = false);
    }
  }

  Future<void> _fetchPoints() async {
    if (_staffId == null) return;
    setState(() => _loadingPoints = true);
    try {
      final res = await _get('api/v1/personal/epis/points/staff/$_staffId');
      if (mounted) setState(() => _points = EpisRequestLogic.parseMap(res));
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingPoints = false);
    }
  }

  Future<void> _fetchCatalog() async {
    if (_staffId == null) return;
    setState(() => _loadingCatalog = true);
    try {
      final staff = EpisRequestLogic.parseMap(
          await _get('api/v1/personal/staff/$_staffId?skip_compliance=1'));
      final ws = EpisRequestLogic.toInt(staff?['workstation_id']);
      if (ws == null) return;
      final res = await _get('api/v1/personal/epis/byWorkstation/$ws');
      if (mounted) setState(() => _catalog = EpisRequestLogic.parseList(res));
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingCatalog = false);
    }
  }

  // ─── Acciones ───────────────────────────────────────────────────────────

  Future<void> _pickResponsible() async {
    final picked = await EpisPickerSheet.show(
      context,
      title: 'Responsable de aprobación',
      icon: Icons.verified_user_outlined,
      searchHint: 'Buscar por nombre o email',
      selected: _responsibleId,
      options: _responsibles
          .map((r) => EpisPickerOption(
                value: r['id'],
                title: EpisRequestLogic.responsibleName(r),
                subtitle: [
                  r['email']?.toString() ?? '',
                  if (EpisRequestLogic.toInt(r['id']) == _defaultResponsibleId)
                    'Asignado a ti',
                ].where((s) => s.isNotEmpty).join(' · '),
              ))
          .toList(),
    );
    if (picked != null) {
      setState(() {
        _responsibleId = EpisRequestLogic.toInt(picked.value);
        _formError = null;
      });
    }
  }

  void _addLine(EpisAddedEpi epi) {
    setState(() {
      _lines.add(EpisRequestLine(
        epiId: epi.epiId,
        name: epi.name,
        quantity: epi.quantity,
        points: EpisRequestLogic.epiPoints(epi.concrete),
        photoUrl: EpisRequestLogic.fileUrl(epi.generic?['photo'], _tenantBase),
      ));
      _formError = null;
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final img = await ImagePicker()
        .pickImage(source: source, imageQuality: 75, maxWidth: 1920);
    if (img != null && mounted) setState(() => _photo = img);
  }

  Future<void> _submit() async {
    final error = EpisRequestLogic.validateForm(
      lines: _lines,
      motivo: _motivo,
      responsibleId: _responsibleId,
      responsibleRequired: _responsibleRequired,
      observations: _obsCtrl.text,
    );
    if (error != null) {
      setState(() => _formError = error);
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(error));
      return;
    }
    setState(() {
      _submitting = true;
      _formError = null;
    });
    try {
      final form = FormData.fromMap(EpisRequestLogic.buildPayload(
        lines: _lines,
        motivo: _motivo,
        responsibleId: _responsibleId,
        observations: _obsCtrl.text,
      ));
      if (EpisRequestLogic.isRotura(_motivo) && _photo != null) {
        form.files.add(MapEntry(
            'motivo_photo',
            await MultipartFile.fromFile(_photo!.path,
                filename: _photo!.name)));
      }
      if (!mounted) return;
      final res = await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/personal/episRequest',
          jsonData: form);
      if (!mounted || res == null) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalSuccessful('Solicitud de EPIs enviada'));
      Navigator.of(context).pop(true);
    } on DioException catch (e) {
      final msg = EpisRequestLogic.errorFromDio(e);
      if (mounted) {
        setState(() => _formError = msg);
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(msg));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ─── UI ─────────────────────────────────────────────────────────────────

  Widget _buildPoints() {
    if (_loadingPoints && _points == null) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 14),
        child: LinearProgressIndicator(minHeight: 2),
      );
    }
    if (!EpisRequestLogic.pointsEnabled(_points)) {
      return const SizedBox.shrink();
    }

    final primary = Theme.of(context).colorScheme.primary;
    final left = EpisRequestLogic.leftPoints(_points);
    final total = EpisRequestLogic.totalPoints(_points);
    final cost = EpisRequestLogic.cartPoints(_lines);
    final after = EpisRequestLogic.pointsAfter(_points, _lines);
    final insufficient = EpisRequestLogic.insufficientPoints(_points, _lines);
    final allowNeg = EpisRequestLogic.allowNegative(_points);

    Widget stat(String label, String value, Color color) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.white.withValues(alpha: 0.85))),
              const SizedBox(height: 2),
              Text(value,
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primary, Color.lerp(primary, Colors.black, 0.25)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.stars_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Text('Mis puntos EPI',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.95),
                      fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              stat('Disponibles', '$left / $total', Colors.white),
              if (cost > 0)
                stat('Esta solicitud', '-$cost', Colors.amber.shade200),
              if (cost > 0)
                stat(
                    'Quedarían',
                    '$after',
                    insufficient
                        ? Colors.red.shade200
                        : Colors.greenAccent.shade100),
            ],
          ),
          if (insufficient)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                allowNeg
                    ? 'Tu saldo quedará en negativo. Tu responsable ha habilitado esta opción para ti.'
                    : 'No dispones de puntos suficientes. Puedes enviar la solicitud igualmente, pero puede ser rechazada por tu responsable.',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCatalog() {
    if (_staffId == null) return const SizedBox.shrink();
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Icon(Icons.menu_book_outlined, color: primary),
          title: const Text('Catálogo de EPIs de mi puesto',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
          trailing: _loadingCatalog
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : EpisTagChip(label: '${_catalog.length}', color: primary),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          children: _catalog.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                        _loadingCatalog
                            ? 'Cargando…'
                            : 'No hay EPIs asignados a tu puesto de trabajo.',
                        style: TextStyle(color: Colors.grey.shade600)),
                  )
                ]
              : _catalog.map(_buildCatalogItem).toList(),
        ),
      ),
    );
  }

  Widget _buildCatalogItem(Map<String, dynamic> e) {
    final primary = Theme.of(context).colorScheme.primary;
    final caption = TextStyle(fontSize: 12, color: Colors.grey.shade700);
    final cat = e['category'] is Map ? e['category']['name']?.toString() : null;
    final brandModel = [e['brand'], e['model']]
        .where((s) => s != null && '$s'.trim().isNotEmpty)
        .join(' · ');
    final sheet = e['tech_sheet_url']?.toString();
    final manual = e['manual_url']?.toString();

    Widget link(String label, IconData icon, String url) => OutlinedButton.icon(
          onPressed: () =>
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          icon: Icon(icon, size: 15),
          label: Text(label, style: const TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(
            foregroundColor: primary,
            side: BorderSide(color: primary.withValues(alpha: 0.4)),
            visualDensity: VisualDensity.compact,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        );

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EpisThumb(
              url: e['photo_url']?.toString() ??
                  EpisRequestLogic.fileUrl(e['photo'], _tenantBase),
              size: 64),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e['name_epis']?.toString() ?? '',
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600)),
                if (cat != null) Text(cat, style: caption),
                if ((e['type_of_protection'] ?? '').toString().isNotEmpty)
                  Text('Protección: ${e['type_of_protection']}',
                      style: caption),
                if (brandModel.isNotEmpty) Text(brandModel, style: caption),
                if ((e['usage_criteria'] ?? '').toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Uso: ${e['usage_criteria']}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: caption),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (sheet != null && sheet.isNotEmpty)
                      link('Ficha técnica', Icons.description_outlined, sheet),
                    if (manual != null && manual.isNotEmpty)
                      link('Manual', Icons.menu_book_outlined, manual),
                    TextButton.icon(
                      onPressed: () => _addKey.currentState?.preset(e),
                      icon: const Icon(Icons.add_circle_outline, size: 16),
                      label: const Text('Solicitar',
                          style: TextStyle(fontSize: 12)),
                      style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestData() {
    final primary = Theme.of(context).colorScheme.primary;
    final responsible = _responsibles.cast<Map?>().firstWhere(
        (r) => EpisRequestLogic.toInt(r?['id']) == _responsibleId,
        orElse: () => null);

    return EpisSectionCard(
      title: 'Datos de la solicitud',
      icon: Icons.assignment_outlined,
      children: [
        EpisPickerField(
          label: 'Responsable de aprobación',
          required: _responsibleRequired,
          value: responsible == null
              ? null
              : EpisRequestLogic.responsibleLabel(responsible),
          helper:
              _responsibleId != null && _responsibleId == _defaultResponsibleId
                  ? 'Responsable asignado a este trabajador'
                  : null,
          loading: _loadingResponsibles,
          onTap: _responsibles.isEmpty ? null : _pickResponsible,
        ),
        const SizedBox(height: 14),
        Text('Motivo de la solicitud *',
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: EpisRequestLogic.motivoOptions.map((m) {
            final sel = _motivo == m;
            return ChoiceChip(
              label: Text(m),
              selected: sel,
              onSelected: (_) => setState(() {
                _motivo = m;
                _formError = null;
              }),
              selectedColor: primary.withValues(alpha: 0.15),
              labelStyle: TextStyle(
                  fontSize: 12.5,
                  color: sel ? primary : Colors.grey.shade800,
                  fontWeight: sel ? FontWeight.w600 : FontWeight.normal),
              side: BorderSide(color: sel ? primary : Colors.grey.shade300),
              showCheckmark: false,
            );
          }).toList(),
        ),
        if (EpisRequestLogic.isRotura(_motivo)) ...[
          const SizedBox(height: 14),
          _buildPhotoPicker(primary),
        ],
        if (EpisRequestLogic.needsObservations(_motivo)) ...[
          const SizedBox(height: 14),
          TextField(
            controller: _obsCtrl,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => setState(() => _formError = null),
            decoration: InputDecoration(
              labelText: 'Observaciones *',
              hintText: 'Explica brevemente qué ha ocurrido',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              isDense: true,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPhotoPicker(Color primary) {
    final btnStyle = OutlinedButton.styleFrom(
      foregroundColor: primary,
      side: BorderSide(color: primary.withValues(alpha: 0.4)),
      minimumSize: const Size(0, 42),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Fotografía de la rotura',
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700)),
        const SizedBox(height: 6),
        if (_photo != null)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  File(_photo!.path),
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 160,
                    color: Colors.grey.shade100,
                    alignment: Alignment.center,
                    child: Text(_photo?.name ?? '',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
                  ),
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.black54,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _photo = null),
                  ),
                ),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Cámara'),
                  style: btnStyle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Galería'),
                  style: btnStyle,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildCart() {
    final primary = Theme.of(context).colorScheme.primary;
    final pointsOn = EpisRequestLogic.pointsEnabled(_points);
    return EpisSectionCard(
      title: 'EPIs de la solicitud',
      icon: Icons.inventory_2_outlined,
      trailing: _lines.isEmpty
          ? null
          : EpisTagChip(
              label: '${EpisRequestLogic.totalUnits(_lines)} uds.',
              color: primary),
      children: _lines.isEmpty
          ? [const EpisEmptyCart()]
          : _lines
              .map((l) => EpisCartLine(
                    name: l.name,
                    photoUrl: l.photoUrl,
                    subtitle: pointsOn && l.points > 0
                        ? '${l.totalPoints} pts'
                        : null,
                    quantity: l.quantity,
                    onQuantity: (q) => setState(() => l.quantity = q),
                    onRemove: () => setState(() => _lines.remove(l)),
                  ))
              .toList(),
    );
  }

  Widget _buildBottomBar() {
    final n = _lines.length;
    return EpisBottomBar(
      error: _formError,
      child: EpisPrimaryButton(
        label: n == 0
            ? 'Enviar solicitud'
            : 'Enviar solicitud ($n ${n == 1 ? 'EPI' : 'EPIs'})',
        icon: Icons.send,
        loading: _submitting,
        onPressed: n == 0 ? null : _submit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      codeTitle: 'Crear solicitud de EPIs',
      goBack: true,
      padding: 16,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      widgetBottom: _buildBottomBar(),
      widgetList: [
        if (_staffId == null)
          const EpisNotice(
              text: 'Tu usuario no tiene ficha de trabajador. No podrás '
                  'enviar solicitudes de EPIs hasta que te la asignen.'),
        _buildPoints(),
        _buildCatalog(),
        _buildRequestData(),
        EpisAddEpiCard(
          key: _addKey,
          tenantBase: _tenantBase,
          isAlreadyAdded: (id) => EpisRequestLogic.alreadyAdded(_lines, id),
          onAdd: _addLine,
        ),
        _buildCart(),
      ],
    );
  }
}
