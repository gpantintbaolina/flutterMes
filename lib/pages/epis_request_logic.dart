/// Lógica pura de la solicitud de EPIs (igual que la web,
/// `MesPersonalEpisRequestForm.vue` en el portal PRL).
///
/// Sin dependencias de UI para poder testearla: parseo de respuestas,
/// etiquetas, puntos, validación y payload del `POST api/v1/personal/episRequest`.
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_application_1/hooks/is_json.dart';

/// Una línea del carrito de la solicitud (un EPI concreto + cantidad).
class EpisRequestLine {
  /// Id del EPI concreto (`epis_by_parameters.id`), el que espera el backend
  /// como `epi_id` en `details`.
  final int epiId;
  final String name;
  final String? photoUrl;
  int quantity;

  /// Puntos por unidad del EPI.
  final num points;

  EpisRequestLine({
    required this.epiId,
    required this.name,
    required this.quantity,
    this.photoUrl,
    this.points = 0,
  });

  num get totalPoints => points * quantity;
}

class EpisRequestLogic {
  /// Motivos del portal PRL (mismo orden que la web).
  static const List<String> motivoOptions = [
    'Reposición por desgaste',
    'Rotura',
    'Pérdida',
    'Nueva incorporación',
    'Cambio de talla',
    'Cambio de puesto',
    'Entrega inicial',
    'Otros',
  ];

  /// Tenants donde el backend exige responsable de aprobación
  /// (`EpisRequestController@store`). El portal `esmasaprl` usa la API de
  /// `esmasa`, así que también aplica.
  static const List<String> _responsibleRequiredTenants = [
    'esmasa',
    'esmasaprl',
    'demoprl',
  ];

  static bool requiresResponsible(String tenant) =>
      _responsibleRequiredTenants.contains(tenant.toLowerCase());

  static bool isRotura(String? motivo) => motivo == 'Rotura';

  static bool needsObservations(String? motivo) =>
      motivo == 'Pérdida' || motivo == 'Otros';

  // ─── Parseo ─────────────────────────────────────────────────────────────

  /// Extrae la lista de `{success, data: [...]}` o de una lista directa.
  static List<Map<String, dynamic>> parseList(dynamic res) {
    dynamic data = res is Map ? res['data'] : res;
    if (data is Map && data['data'] is List) data = data['data'];
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static Map<String, dynamic>? parseMap(dynamic res) {
    final data = res is Map ? res['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : null;
  }

  static int? toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '');
  }

  static num toNum(dynamic v) {
    if (v is num) return v;
    return num.tryParse(v?.toString() ?? '') ?? 0;
  }

  /// URL absoluta de un fichero del tenant. El backend devuelve rutas
  /// relativas (`tenantesmasa/app/public/...`); [tenantBase] es la URL base
  /// del tenant con `/` final (`https://esmasa.tenant.../`).
  static String? fileUrl(dynamic path, String tenantBase) {
    final p = path?.toString().trim() ?? '';
    if (p.isEmpty) return null;
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    final base = tenantBase.endsWith('/') ? tenantBase : '$tenantBase/';
    return '$base${p.startsWith('/') ? p.substring(1) : p}';
  }

  // ─── Etiquetas ──────────────────────────────────────────────────────────

  /// "Apellido Nombre (email)" como en la web.
  static String responsibleLabel(Map r) {
    final resum = r['resum']?.toString().trim() ?? '';
    if (resum.isNotEmpty) return resum;
    final name = '${r['first_last_name'] ?? ''} ${r['name'] ?? ''}'.trim();
    final email = r['email']?.toString() ?? '';
    return email.isEmpty ? name : '$name ($email)';
  }

  static String responsibleName(Map r) {
    final name = '${r['name'] ?? ''} ${r['first_last_name'] ?? ''}'.trim();
    return name.isNotEmpty ? name : (r['email']?.toString() ?? '');
  }

  /// Denominación del EPI genérico: "Nombre - descripción".
  static String genericEpiLabel(Map e) {
    final name = e['name_epis']?.toString() ?? '';
    final desc = e['description']?.toString().trim() ?? '';
    return desc.isEmpty ? name : '$name - $desc';
  }

  static String variationLabel(Map v) =>
      (v['description'] ?? v['fullname'] ?? '').toString();

  /// Nombre del EPI concreto (`alt_name`), con fallback al genérico.
  static String concreteEpiName(Map item) {
    final alt = item['alt_name']?.toString().trim() ?? '';
    if (alt.isNotEmpty) return alt;
    final epi = item['epi'];
    return epi is Map ? genericEpiLabel(epi) : 'EPI';
  }

  /// Puntos por unidad: la web lee `epi_points` en raíz, pero el backend lo
  /// devuelve dentro de `epi`. Se miran los dos.
  static num epiPoints(Map item) {
    final root = item['epi_points'];
    if (root != null) return toNum(root);
    final epi = item['epi'];
    return epi is Map ? toNum(epi['epi_points']) : 0;
  }

  // ─── Carrito ────────────────────────────────────────────────────────────

  static bool alreadyAdded(List<EpisRequestLine> lines, int epiId) =>
      lines.any((l) => l.epiId == epiId);

  static num cartPoints(List<EpisRequestLine> lines) =>
      lines.fold<num>(0, (sum, l) => sum + l.totalPoints);

  static int totalUnits(List<EpisRequestLine> lines) =>
      lines.fold<int>(0, (sum, l) => sum + l.quantity);

  /// `null` si es válida; si no, el mensaje.
  static String? validateQuantity(String text) {
    final t = text.trim();
    if (t.isEmpty) return 'Indica la cantidad';
    final n = int.tryParse(t);
    if (n == null) return 'Debe ser un número entero';
    if (n < 1) return 'Mínimo 1';
    if (n > 999) return 'Máximo 999';
    return null;
  }

  // ─── Puntos ─────────────────────────────────────────────────────────────

  static bool pointsEnabled(Map? points) =>
      points != null && points['points_enabled'] != false;

  static num leftPoints(Map? points) => toNum(points?['left_points']);

  static num totalPoints(Map? points) => toNum(points?['total_points']);

  static bool allowNegative(Map? points) =>
      points?['allow_negative_points'] == true ||
      points?['allow_negative_points'] == 1;

  static num pointsAfter(Map? points, List<EpisRequestLine> lines) =>
      leftPoints(points) - cartPoints(lines);

  static bool insufficientPoints(Map? points, List<EpisRequestLine> lines) {
    final cost = cartPoints(lines);
    return cost > 0 && pointsAfter(points, lines) < 0;
  }

  // ─── Validación y envío ─────────────────────────────────────────────────

  /// Primer error del formulario o `null` si se puede enviar.
  static String? validateForm({
    required List<EpisRequestLine> lines,
    required String? motivo,
    required int? responsibleId,
    required bool responsibleRequired,
    required String observations,
  }) {
    if (responsibleRequired && responsibleId == null) {
      return 'Selecciona un responsable de aprobación';
    }
    if (motivo == null || motivo.isEmpty) {
      return 'Selecciona el motivo de la solicitud';
    }
    if (needsObservations(motivo) && observations.trim().isEmpty) {
      return 'Indica unas observaciones para el motivo "$motivo"';
    }
    if (lines.isEmpty) return 'Añade al menos un EPI a la solicitud';
    return null;
  }

  /// Campos del `FormData` (sin la foto, que se añade aparte como fichero).
  /// `details` va como JSON string, igual que la web.
  static Map<String, dynamic> buildPayload({
    required List<EpisRequestLine> lines,
    required String? motivo,
    required int? responsibleId,
    required String observations,
  }) {
    final obs = observations.trim();
    return {
      if (responsibleId != null) 'responsible_id': responsibleId,
      'details': jsonEncode(lines
          .map((l) => {
                'epi_id': l.epiId,
                'epi_name': l.name,
                'quantity': l.quantity,
                'epi_points': l.points,
              })
          .toList()),
      if (motivo != null && motivo.isNotEmpty) 'motivo': motivo,
      if (obs.isNotEmpty) 'motivo_observations': obs,
    };
  }

  /// Mensaje de un error de Dio: cuerpo de la respuesta o, como hace
  /// `GetHttpClientCustom`, el JSON en `message`.
  static String errorFromDio(DioException e) {
    final data = e.response?.data;
    final body = data is Map
        ? data
        : (isJSON(data?.toString() ?? '') ?? isJSON(e.message ?? ''));
    return extractErrorMessage(body ?? e.message);
  }

  /// Mensaje de error del backend (`message`, o el primero de `errors`).
  static String extractErrorMessage(dynamic body) {
    if (body is! Map) {
      final s = body?.toString() ?? '';
      return s.isEmpty ? 'No se pudo enviar la solicitud' : s;
    }
    final errors = body['errors'];
    if (errors is String && errors.trim().isNotEmpty) return errors;
    if (errors is Map) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty) return value.first.toString();
        if (value is String && value.trim().isNotEmpty) return value;
      }
    }
    final message = body['message'];
    if (message == 'Staff not found') {
      return 'Tu usuario no tiene ficha de trabajador. '
          'Contacta con tu responsable de PRL.';
    }
    if (message is String && message.trim().isNotEmpty) return message;
    return 'No se pudo enviar la solicitud';
  }

  // ─── Mis solicitudes ────────────────────────────────────────────────────

  static String statusName(Map req) {
    final s = req['status'];
    if (s is Map && s['name'] != null) return s['name'].toString();
    return episStatusName(toInt(req['statusId']));
  }

  /// Tipo visual del estado para el color del chip.
  static EpisStatusKind statusKind(Map req) =>
      episStatusKindFromName(statusName(req));

  /// Resumen de EPIs de la solicitud (agrupa lotes como la web).
  static String summary(Map req) {
    final s = req['epi_summary']?.toString().trim() ?? '';
    if (s.isNotEmpty) return s;
    final epi = req['epi'];
    final name = epi is Map ? (epi['alt_name'] ?? '').toString() : '';
    return name.isEmpty ? 'EPI' : '$name (×${req['quantity'] ?? 1})';
  }

  static List<Map<String, dynamic>> batchLines(Map req) {
    final lines = req['batch_lines'];
    if (lines is List && lines.isNotEmpty) {
      return lines
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    final epi = req['epi'];
    return [
      {
        'id': req['id'],
        'epi_name': epi is Map ? epi['alt_name'] : 'EPI',
        'quantity': req['quantity'],
        'status': statusName(req),
      }
    ];
  }

  /// `2026-11-06 00:00:00` → `06/11/2026`.
  static String formatDate(dynamic raw) {
    final s = raw?.toString() ?? '';
    final d = DateTime.tryParse(s);
    if (d == null) return s;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }
}

/// Tipo visual de un estado (solicitud, asignación o solicitud grupal).
enum EpisStatusKind { pending, approved, done, rejected, info }

/// Tipo visual por nombre del backend (`status.name`). Vale para los
/// estados de solicitud/asignación (`epis_status`) y de solicitud grupal
/// (`epis_group_request_statuses`: Pendiente, Aprobada, Rechazada…).
EpisStatusKind episStatusKindFromName(String name) {
  final n = name.toLowerCase();
  if (n.contains('rechaz')) return EpisStatusKind.rejected;
  if (n.contains('información')) return EpisStatusKind.info;
  if (n.contains('recibid') || n.contains('entregad')) {
    return EpisStatusKind.done;
  }
  if (n.contains('aprob')) return EpisStatusKind.approved;
  return EpisStatusKind.pending;
}

/// Nombre de `epis_status` por id (solicitudes y asignaciones).
String episStatusName(int? id) => switch (id) {
      1 => 'Solicitado',
      2 => 'Entregado',
      3 => 'Aprobado',
      4 => 'Rechazado',
      5 => 'Rechazado por falta de stock',
      6 => 'Recibido',
      7 => 'Pendiente de más información',
      _ => 'Sin estado',
    };
