/// Tests unitarios para la gestión de EPIs: asignaciones (acciones por
/// tenant y caducidad), aprobación individual y solicitud grupal.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/epis_management_logic.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';

Map<String, dynamic> _assignment({
  int status = 2,
  int staffId = 5,
  String? sign,
  String? responsibleSign,
  String? expiration,
  String? document,
  bool pendingExpiry = false,
  String? notificationsOff,
}) =>
    {
      'id': 1,
      'statusId': status,
      'staff_id': staffId,
      'sign': sign,
      'responsible_sign': responsibleSign,
      'expiration': expiration,
      'document': document,
      'has_pending_expiry_request': pendingExpiry,
      'expiry_notifications_disabled_at': notificationsOff,
    };

void main() {
  group('variant', () {
    test('tenants PRL', () {
      for (final t in ['esmasa', 'esmasaprl', 'demoprl', 'prltesting']) {
        expect(EpisAssignmentLogic.variant(t), EpisAssignmentVariant.prl);
      }
    });

    test('fisevi y resto', () {
      expect(EpisAssignmentLogic.variant('fisevi'),
          EpisAssignmentVariant.fisevi);
      expect(EpisAssignmentLogic.variant('stivella'),
          EpisAssignmentVariant.standard);
    });
  });

  test('isEpiAdmin por grupos', () {
    expect(EpisAssignmentLogic.isEpiAdmin(['Personal']), isFalse);
    expect(EpisAssignmentLogic.isEpiAdmin(['Personal', 'Administrador PRL']),
        isTrue);
  });

  test('expiryQuery', () {
    expect(EpisAssignmentLogic.expiryQuery(''), '');
    expect(EpisAssignmentLogic.expiryQuery('expired'), '&expired=1');
    expect(EpisAssignmentLogic.expiryQuery('expiring_soon'),
        '&expiring_days=30');
  });

  group('actions', () {
    List<EpisAssignmentAction> act(Map a,
            {EpisAssignmentVariant v = EpisAssignmentVariant.prl,
            int? me = 5}) =>
        EpisAssignmentLogic.actions(a, variant: v, myStaffId: me);

    test('el trabajador firma su entrega pendiente', () {
      expect(act(_assignment()), contains(EpisAssignmentAction.workerSign));
    });

    test('no firma la de otro ni una ya firmada', () {
      expect(act(_assignment(staffId: 9)),
          isNot(contains(EpisAssignmentAction.workerSign)));
      expect(act(_assignment(sign: 'x.png')),
          isNot(contains(EpisAssignmentAction.workerSign)));
    });

    test('fisevi: firma cualquiera y cambia fecha en Entregado', () {
      final a = act(_assignment(staffId: 9),
          v: EpisAssignmentVariant.fisevi);
      expect(a, contains(EpisAssignmentAction.workerSign));
      expect(a, contains(EpisAssignmentAction.changeDeliveryDate));
    });

    test('PRL: responsable firma en Aprobado sin su firma', () {
      expect(act(_assignment(status: 3)),
          contains(EpisAssignmentAction.responsibleSign));
      expect(act(_assignment(status: 3, responsibleSign: 'r.png')),
          isNot(contains(EpisAssignmentAction.responsibleSign)));
      expect(
          act(_assignment(status: 3), v: EpisAssignmentVariant.standard),
          isNot(contains(EpisAssignmentAction.responsibleSign)));
    });

    test('standard: fecha y recibido en Entregado/Aprobado', () {
      for (final st in [2, 3]) {
        final a = act(_assignment(status: st),
            v: EpisAssignmentVariant.standard);
        expect(a, contains(EpisAssignmentAction.changeDeliveryDate));
        expect(a, contains(EpisAssignmentAction.markReceived));
      }
      expect(
          act(_assignment(status: 6), v: EpisAssignmentVariant.standard),
          isNot(contains(EpisAssignmentAction.markReceived)));
    });

    test('solicitud por caducidad solo propia y con caducidad', () {
      final a = _assignment(status: 6, expiration: '2026-01-01');
      expect(act(a), contains(EpisAssignmentAction.requestByExpiry));
      expect(act(a, me: 9),
          isNot(contains(EpisAssignmentAction.requestByExpiry)));
      expect(
          act(_assignment(
              status: 6, expiration: '2026-01-01', pendingExpiry: true)),
          isNot(contains(EpisAssignmentAction.requestByExpiry)));
      expect(
          act(_assignment(
              status: 6,
              expiration: '2026-01-01',
              notificationsOff: '2026-02-01')),
          isNot(contains(EpisAssignmentAction.requestByExpiry)));
      expect(act(_assignment(status: 6)),
          isNot(contains(EpisAssignmentAction.requestByExpiry)));
    });

    test('ver documento si hay', () {
      expect(act(_assignment(document: 'a.pdf')),
          contains(EpisAssignmentAction.viewDocument));
    });
  });

  group('expiry', () {
    final today = DateTime(2026, 11, 22);

    test('sin caducidad', () {
      expect(EpisAssignmentLogic.expiry({}, today: today), EpisExpiry.none);
    });

    test('caducado (hoy incluido)', () {
      expect(
          EpisAssignmentLogic.expiry({'expiration': '2026-11-22'},
              today: today),
          EpisExpiry.expired);
      expect(
          EpisAssignmentLogic.expiry({'expiration': '2026-01-01'},
              today: today),
          EpisExpiry.expired);
    });

    test('pronto (≤30 días) y ok', () {
      expect(
          EpisAssignmentLogic.expiry({'expiration': '2026-12-20'},
              today: today),
          EpisExpiry.soon);
      expect(
          EpisAssignmentLogic.expiry({'expiration': '2027-03-01'},
              today: today),
          EpisExpiry.ok);
    });
  });

  test('nombres de asignación', () {
    final a = {
      'episepis': {
        'alt_name': 'Casco - Blanco',
        'epi': {'photo': 'p.jpg'}
      },
      'staffstaff': {'fullname': 'Ana Pérez'},
    };
    expect(EpisAssignmentLogic.epiName(a), 'Casco - Blanco');
    expect(EpisAssignmentLogic.epiPhoto(a), 'p.jpg');
    expect(EpisAssignmentLogic.workerName(a), 'Ana Pérez');
    expect(EpisAssignmentLogic.formatApiDate(DateTime(2026, 3, 7)),
        '2026-03-07');
  });

  test('nombres de estado por id (tabla epis_status)', () {
    expect(episStatusName(2), 'Entregado');
    expect(episStatusName(3), 'Aprobado');
    expect(episStatusName(7), 'Pendiente de más información');
    expect(episStatusKindFromName('Aprobada Parcialmente'),
        EpisStatusKind.approved);
    expect(episStatusKindFromName('Rechazada'), EpisStatusKind.rejected);
  });

  group('aprobación individual', () {
    test('solo Solicitado', () {
      expect(
          EpisApprovalLogic.canApproveIndividual({
            'status': {'name': 'Solicitado'}
          }),
          isTrue);
      expect(
          EpisApprovalLogic.canApproveIndividual({
            'status': {'name': 'Aprobado'}
          }),
          isFalse);
    });

    test('payload', () {
      expect(
          EpisApprovalLogic.individualPayload(
              requestId: 51, approve: false, comments: ' sin stock '),
          {'status': 'rejected', 'request_id': 51, 'comments': 'sin stock'});
    });
  });

  group('solicitud grupal', () {
    test('estado y aprobable', () {
      expect(EpisGroupLogic.statusName({'status_id': 4}),
          'Aprobada Parcialmente');
      expect(
          EpisGroupLogic.canApprove({
            'status': {'name': 'Pendiente'}
          }),
          isTrue);
      expect(EpisGroupLogic.canApprove({'status_id': 2}), isFalse);
    });

    test('decisión desde detalle', () {
      final d = EpisGroupDetailDecision.fromDetail({
        'id': 52,
        'quantity': 3,
        'comments': 'tres',
        'epi': {'alt_name': 'Guantes - XL'},
        'status': {'name': 'Aprobada'},
      });
      expect(d.detailId, 52);
      expect(d.name, 'Guantes - XL');
      expect(d.status, 'approved');
      expect(EpisGroupDetailDecision.fromDetail({'status': {'name': 'Pendiente'}})
          .status, isNull);
    });

    test('validar decisiones', () {
      final a = EpisGroupDetailDecision(detailId: 1, name: 'A', quantity: 1);
      final b = EpisGroupDetailDecision(
          detailId: 2, name: 'B', quantity: 1, status: 'rejected');
      expect(EpisGroupLogic.validateDecisions([]), isNotNull);
      expect(EpisGroupLogic.validateDecisions([a, b]), 'Falta decidir 1 EPI');
      a.status = 'approved';
      expect(EpisGroupLogic.validateDecisions([a, b]), isNull);
    });

    test('payload de aprobación con details en JSON', () {
      final p = EpisGroupLogic.approvalPayload(
        requestId: 30,
        comments: 'ok',
        decisions: [
          EpisGroupDetailDecision(
              detailId: 52,
              name: 'Guantes',
              quantity: 3,
              status: 'approved',
              comment: ' bien ')
        ],
      );
      expect(p['request_id'], 30);
      final details = jsonDecode(p['details']) as List;
      expect(details.single['req_detail_id'], 52);
      expect(details.single['status'], 'approved');
      expect(details.single['comments'], 'bien');
    });

    test('crear: validación y payload', () {
      expect(EpisGroupLogic.validateCreate([]), isNotNull);
      final lines = [
        EpisGroupLine(epiId: 7, name: 'Casco', quantity: 2, comment: 'obra'),
        EpisGroupLine(epiId: 8, name: 'Gafas', quantity: 3),
      ];
      expect(EpisGroupLogic.validateCreate(lines), isNull);
      expect(EpisGroupLogic.totalUnits(lines), 5);
      final p = EpisGroupLogic.createPayload(comments: ' equipo A ', lines: lines);
      expect(p['comments'], 'equipo A');
      final details = jsonDecode(p['details']) as List;
      expect(details.first,
          {'epi_id': 7, 'epi_name': 'Casco', 'quantity': 2, 'comments': 'obra'});
    });
  });
}
