/// Lógica pura de la gestión de EPIs: asignaciones
/// (`MesPersonalEpisPersonalRelation.vue`), aprobación de solicitudes
/// individuales y grupales (`MesPersonalEpisRequestApproval.vue`) y
/// solicitud grupal (`EpisGroupRequestForm.vue`).
library;

import 'dart:convert';

import 'package:flutter_application_1/pages/epis_request_logic.dart';

/// Variante de la pantalla de asignaciones según el tenant (como la web).
enum EpisAssignmentVariant {
  /// demoprl, prltesting, esmasa, esmasaprl, electricfor: firma del
  /// responsable y solicitud por caducidad.
  prl,

  /// fisevi: cambiar fecha de entrega y método de recepción (firma).
  fisevi,

  /// Resto: cambiar fecha, marcar recibido y solicitud por caducidad.
  standard,
}

/// Acciones sobre una asignación.
enum EpisAssignmentAction {
  /// El trabajador firma la recepción (`POST assignment/sign/{id}`).
  workerSign,

  /// El responsable firma la entrega (dibujada o con su firma guardada).
  responsibleSign,
  changeDeliveryDate,
  markReceived,
  requestByExpiry,
  viewDocument,
}

enum EpisExpiry { none, ok, soon, expired }

class EpisAssignmentLogic {
  static const _prlTenants = [
    'demoprl',
    'prltesting',
    'esmasa',
    'esmasaprl',
    'electricfor',
  ];

  /// Roles con gestión de EPIs (botón "Entregas pendientes de firma").
  static const adminGroups = [
    'Administrador EPI',
    'Responsable de Almacén',
    'Personal de Prevención',
    'Administrador del sistema',
    'Administrador PRL',
  ];

  static EpisAssignmentVariant variant(String tenant) {
    final t = tenant.toLowerCase();
    if (_prlTenants.contains(t)) return EpisAssignmentVariant.prl;
    if (t == 'fisevi') return EpisAssignmentVariant.fisevi;
    return EpisAssignmentVariant.standard;
  }

  static bool isEpiAdmin(List groups) =>
      groups.any((g) => adminGroups.contains(g.toString()));

  /// Filtro de caducidad de la web → query extra del listado.
  static String expiryQuery(String filter) => switch (filter) {
        'expired' => '&expired=1',
        'expiring_soon' => '&expiring_days=30',
        _ => '',
      };

  static int? statusId(Map a) => EpisRequestLogic.toInt(a['statusId']);

  static String statusName(Map a) {
    final s = a['status'];
    if (s is Map && s['name'] != null) return s['name'].toString();
    return episStatusName(statusId(a));
  }

  static bool _has(dynamic v) => v != null && v.toString().trim().isNotEmpty;

  static bool isMine(Map a, int? myStaffId) =>
      myStaffId != null && EpisRequestLogic.toInt(a['staff_id']) == myStaffId;

  /// Acciones disponibles (mismas condiciones que la web; la firma del
  /// trabajador y la solicitud por caducidad, solo sobre las propias, que
  /// es lo que acepta el backend).
  static List<EpisAssignmentAction> actions(
    Map a, {
    required EpisAssignmentVariant variant,
    required int? myStaffId,
  }) {
    final st = statusId(a);
    final mine = isMine(a, myStaffId);
    final out = <EpisAssignmentAction>[];

    final unsigned = !_has(a['sign']);
    if (st == 2 &&
        unsigned &&
        (mine || variant == EpisAssignmentVariant.fisevi)) {
      out.add(EpisAssignmentAction.workerSign);
    }
    if (variant == EpisAssignmentVariant.prl &&
        st == 3 &&
        !_has(a['responsible_sign'])) {
      out.add(EpisAssignmentAction.responsibleSign);
    }
    if (variant == EpisAssignmentVariant.standard && (st == 2 || st == 3)) {
      out.add(EpisAssignmentAction.changeDeliveryDate);
      out.add(EpisAssignmentAction.markReceived);
    }
    if (variant == EpisAssignmentVariant.fisevi && st == 2) {
      out.add(EpisAssignmentAction.changeDeliveryDate);
    }
    if (mine && canRequestByExpiry(a)) {
      out.add(EpisAssignmentAction.requestByExpiry);
    }
    if (_has(a['document'])) out.add(EpisAssignmentAction.viewDocument);
    return out;
  }

  /// Igual que `canRequestByExpiry` de la web.
  static bool canRequestByExpiry(Map a) {
    final st = statusId(a);
    if (st != 2 && st != 6) return false;
    if (!_has(a['expiration'])) return false;
    if (_has(a['expiry_notifications_disabled_at'])) return false;
    if (a['has_pending_expiry_request'] == true) return false;
    return true;
  }

  static EpisExpiry expiry(Map a, {DateTime? today}) {
    final exp = DateTime.tryParse(a['expiration']?.toString() ?? '');
    if (exp == null) return EpisExpiry.none;
    final now = today ?? DateTime.now();
    final d0 = DateTime(now.year, now.month, now.day);
    final e0 = DateTime(exp.year, exp.month, exp.day);
    if (!e0.isAfter(d0)) return EpisExpiry.expired;
    if (e0.difference(d0).inDays <= 30) return EpisExpiry.soon;
    return EpisExpiry.ok;
  }

  static String epiName(Map a) {
    final e = a['episepis'];
    if (e is Map && _has(e['alt_name'])) return e['alt_name'].toString();
    return 'EPI';
  }

  static String? epiPhoto(Map a) {
    final e = a['episepis'];
    final epi = e is Map ? e['epi'] : null;
    return epi is Map ? epi['photo']?.toString() : null;
  }

  static String workerName(Map a) {
    final s = a['staffstaff'];
    if (s is! Map) return '';
    final full = s['fullname']?.toString().trim() ?? '';
    return full.isNotEmpty
        ? full
        : '${s['name'] ?? ''} ${s['first_last_name'] ?? ''}'.trim();
  }

  /// `deliver` para el formulario `PUT assignment/date/{id}`.
  static String formatApiDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

class EpisApprovalLogic {
  /// Solo se aprueban las individuales en "Solicitado" (como la web).
  static bool canApproveIndividual(Map req) =>
      EpisRequestLogic.statusName(req) == 'Solicitado';

  static Map<String, dynamic> individualPayload({
    required int requestId,
    required bool approve,
    required String comments,
  }) =>
      {
        'status': approve ? 'approved' : 'rejected',
        'request_id': requestId,
        'comments': comments.trim(),
      };

  static String requesterName(Map req) {
    final s = req['staff'];
    if (s is Map) {
      final full = s['fullname']?.toString().trim() ?? '';
      if (full.isNotEmpty) return full;
      return '${s['name'] ?? ''} ${s['first_last_name'] ?? ''}'.trim();
    }
    return '';
  }
}

/// Decisión del aprobador sobre una línea de una solicitud grupal.
class EpisGroupDetailDecision {
  final int detailId;
  final String name;
  final int quantity;
  final String requesterComment;

  /// `approved`, `rejected` o `null` (sin decidir).
  String? status;
  String comment;

  EpisGroupDetailDecision({
    required this.detailId,
    required this.name,
    required this.quantity,
    this.requesterComment = '',
    this.status,
    this.comment = '',
  });

  /// Desde `epis/request/detail/list` (preselecciona lo ya decidido).
  factory EpisGroupDetailDecision.fromDetail(Map d) {
    final st = d['status'] is Map ? d['status']['name']?.toString() : null;
    return EpisGroupDetailDecision(
      detailId: EpisRequestLogic.toInt(d['id']) ?? 0,
      name:
          d['epi'] is Map ? (d['epi']['alt_name'] ?? 'EPI').toString() : 'EPI',
      quantity: EpisRequestLogic.toInt(d['quantity']) ?? 0,
      requesterComment: d['comments']?.toString() ?? '',
      status: switch (st) {
        'Aprobada' => 'approved',
        'Rechazada' => 'rejected',
        _ => null,
      },
    );
  }
}

/// Línea de una solicitud grupal nueva.
class EpisGroupLine {
  final int epiId;
  final String name;
  final String? photoUrl;
  int quantity;
  String comment;

  EpisGroupLine({
    required this.epiId,
    required this.name,
    required this.quantity,
    this.photoUrl,
    this.comment = '',
  });
}

class EpisGroupLogic {
  static String statusName(Map g) {
    final s = g['status'];
    if (s is Map && s['name'] != null) return s['name'].toString();
    return switch (EpisRequestLogic.toInt(g['status_id'])) {
      1 => 'Pendiente',
      2 => 'Aprobada',
      3 => 'Rechazada',
      4 => 'Aprobada Parcialmente',
      _ => 'Sin estado',
    };
  }

  static bool canApprove(Map g) => statusName(g) == 'Pendiente';

  static String requesterName(Map g) {
    final u = g['authuser'];
    if (u is! Map) return '';
    final full = u['fullname']?.toString().trim() ?? '';
    if (full.isNotEmpty) return full;
    return '${u['name'] ?? ''} ${u['first_last_name'] ?? ''}'.trim();
  }

  /// Error si falta decidir alguna línea, o `null`.
  static String? validateDecisions(List<EpisGroupDetailDecision> list) {
    if (list.isEmpty) return 'La solicitud no tiene EPIs';
    final pending = list.where((d) => d.status == null).length;
    if (pending > 0) {
      return pending == 1
          ? 'Falta decidir 1 EPI'
          : 'Faltan por decidir $pending EPIs';
    }
    return null;
  }

  /// `POST epis/request/approval/create`; `details` va como JSON (el
  /// backend hace `json_decode`).
  static Map<String, dynamic> approvalPayload({
    required int requestId,
    required String comments,
    required List<EpisGroupDetailDecision> decisions,
  }) =>
      {
        'request_id': requestId,
        'comments': comments.trim(),
        'details': jsonEncode(decisions
            .map((d) => {
                  'req_detail_id': d.detailId,
                  'name': d.name,
                  'quantity': d.quantity,
                  'status': d.status,
                  'commentsDetail': d.requesterComment,
                  'comments': d.comment.trim(),
                })
            .toList()),
      };

  static String? validateCreate(List<EpisGroupLine> lines) =>
      lines.isEmpty ? 'Añade al menos un EPI a la solicitud' : null;

  /// `POST epis/request/create`: `comments` + `details` en JSON.
  static Map<String, dynamic> createPayload({
    required String comments,
    required List<EpisGroupLine> lines,
  }) =>
      {
        'comments': comments.trim(),
        'details': jsonEncode(lines
            .map((l) => {
                  'epi_id': l.epiId,
                  'epi_name': l.name,
                  'quantity': l.quantity,
                  'comments': l.comment.trim(),
                })
            .toList()),
      };

  static int totalUnits(List<EpisGroupLine> lines) =>
      lines.fold<int>(0, (s, l) => s + l.quantity);
}
