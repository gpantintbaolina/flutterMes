/// Tests unitarios para [EpisRequestLogic]: parseo, etiquetas, puntos,
/// validación y payload de la solicitud de EPIs.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';

EpisRequestLine _line(int id, {int qty = 1, num points = 0}) =>
    EpisRequestLine(epiId: id, name: 'EPI $id', quantity: qty, points: points);

void main() {
  group('parseList', () {
    test('lista directa en data', () {
      expect(
          EpisRequestLogic.parseList({
            'data': [
              {'id': 1}
            ]
          }),
          [
            {'id': 1}
          ]);
    });

    test('paginado data.data', () {
      expect(
          EpisRequestLogic.parseList({
            'data': {
              'data': [
                {'id': 2}
              ]
            }
          }).first['id'],
          2);
    });

    test('respuesta rara → vacío', () {
      expect(EpisRequestLogic.parseList({'data': {}}), isEmpty);
      expect(EpisRequestLogic.parseList(null), isEmpty);
    });
  });

  group('requiresResponsible', () {
    test('esmasa, esmasaprl y demoprl lo exigen', () {
      expect(EpisRequestLogic.requiresResponsible('esmasa'), isTrue);
      expect(EpisRequestLogic.requiresResponsible('esmasaprl'), isTrue);
      expect(EpisRequestLogic.requiresResponsible('demoprl'), isTrue);
    });

    test('otros tenants no', () {
      expect(EpisRequestLogic.requiresResponsible('stivella'), isFalse);
    });
  });

  group('fileUrl', () {
    const base = 'https://esmasa.tenant.preprod-dynamic.getassets-e.com/';

    test('ruta relativa → absoluta', () {
      expect(EpisRequestLogic.fileUrl('tenantesmasa/app/x.jpg', base),
          '${base}tenantesmasa/app/x.jpg');
    });

    test('sin barra doble', () {
      expect(EpisRequestLogic.fileUrl('/a.jpg', base), '${base}a.jpg');
    });

    test('URL absoluta se respeta y vacío → null', () {
      expect(
          EpisRequestLogic.fileUrl('https://x/y.png', base), 'https://x/y.png');
      expect(EpisRequestLogic.fileUrl(null, base), isNull);
      expect(EpisRequestLogic.fileUrl('  ', base), isNull);
    });
  });

  group('etiquetas', () {
    test('responsable usa resum si viene', () {
      expect(
          EpisRequestLogic.responsibleLabel(
              {'resum': 'Perez Carlos (c@x.com)', 'name': 'Carlos'}),
          'Perez Carlos (c@x.com)');
    });

    test('responsable sin resum', () {
      expect(
          EpisRequestLogic.responsibleLabel(
              {'name': 'Carlos', 'first_last_name': 'Perez', 'email': 'c@x'}),
          'Perez Carlos (c@x)');
    });

    test('denominación con y sin descripción', () {
      expect(
          EpisRequestLogic.genericEpiLabel(
              {'name_epis': 'Casco', 'description': 'EN 397'}),
          'Casco - EN 397');
      expect(
          EpisRequestLogic.genericEpiLabel(
              {'name_epis': 'Casco', 'description': null}),
          'Casco');
    });

    test('nombre del EPI concreto: alt_name o genérico', () {
      expect(EpisRequestLogic.concreteEpiName({'alt_name': 'Casco - Blanco'}),
          'Casco - Blanco');
      expect(
          EpisRequestLogic.concreteEpiName({
            'epi': {'name_epis': 'Casco'}
          }),
          'Casco');
    });
  });

  group('epiPoints', () {
    test('lee en raíz o dentro de epi', () {
      expect(EpisRequestLogic.epiPoints({'epi_points': 5}), 5);
      expect(
          EpisRequestLogic.epiPoints({
            'epi': {'epi_points': '3'}
          }),
          3);
      expect(EpisRequestLogic.epiPoints({'epi': {}}), 0);
    });
  });

  group('cantidad', () {
    test('válidas', () {
      expect(EpisRequestLogic.validateQuantity('1'), isNull);
      expect(EpisRequestLogic.validateQuantity(' 12 '), isNull);
    });

    test('inválidas', () {
      expect(EpisRequestLogic.validateQuantity(''), isNotNull);
      expect(EpisRequestLogic.validateQuantity('0'), isNotNull);
      expect(EpisRequestLogic.validateQuantity('1.5'), isNotNull);
      expect(EpisRequestLogic.validateQuantity('abc'), isNotNull);
      expect(EpisRequestLogic.validateQuantity('1000'), isNotNull);
    });
  });

  group('puntos', () {
    final points = {
      'total_points': 10,
      'left_points': 4,
      'allow_negative_points': false,
      'points_enabled': true,
    };

    test('coste y saldo resultante', () {
      final lines = [_line(1, qty: 2, points: 1), _line(2, points: 1)];
      expect(EpisRequestLogic.cartPoints(lines), 3);
      expect(EpisRequestLogic.pointsAfter(points, lines), 1);
      expect(EpisRequestLogic.insufficientPoints(points, lines), isFalse);
    });

    test('insuficientes', () {
      final lines = [_line(1, qty: 5, points: 1)];
      expect(EpisRequestLogic.insufficientPoints(points, lines), isTrue);
    });

    test('sin coste nunca es insuficiente', () {
      expect(
          EpisRequestLogic.insufficientPoints({'left_points': 0}, [_line(1)]),
          isFalse);
    });

    test('points_enabled', () {
      expect(EpisRequestLogic.pointsEnabled(points), isTrue);
      expect(
          EpisRequestLogic.pointsEnabled({'points_enabled': false}), isFalse);
      expect(EpisRequestLogic.pointsEnabled(null), isFalse);
    });
  });

  group('validateForm', () {
    String? validate({
      List<EpisRequestLine>? lines,
      String? motivo = 'Rotura',
      int? responsible = 2,
      bool required = true,
      String obs = '',
    }) =>
        EpisRequestLogic.validateForm(
          lines: lines ?? [_line(1)],
          motivo: motivo,
          responsibleId: responsible,
          responsibleRequired: required,
          observations: obs,
        );

    test('todo correcto', () => expect(validate(), isNull));

    test('falta responsable cuando el tenant lo exige', () {
      expect(validate(responsible: null), contains('responsable'));
      expect(validate(responsible: null, required: false), isNull);
    });

    test('falta motivo', () {
      expect(validate(motivo: null), contains('motivo'));
    });

    test('Pérdida y Otros piden observaciones', () {
      expect(validate(motivo: 'Pérdida'), contains('observaciones'));
      expect(validate(motivo: 'Otros', obs: 'Se rompió'), isNull);
    });

    test('sin EPIs', () {
      expect(validate(lines: []), contains('EPI'));
    });
  });

  group('buildPayload', () {
    test('details como JSON con epi_id y quantity', () {
      final p = EpisRequestLogic.buildPayload(
        lines: [_line(7, qty: 3, points: 2)],
        motivo: 'Pérdida',
        responsibleId: 684,
        observations: '  Se perdió ',
      );
      expect(p['responsible_id'], 684);
      expect(p['motivo'], 'Pérdida');
      expect(p['motivo_observations'], 'Se perdió');
      final details = jsonDecode(p['details']) as List;
      expect(details.single['epi_id'], 7);
      expect(details.single['quantity'], 3);
      expect(details.single['epi_points'], 2);
    });

    test('omite campos vacíos', () {
      final p = EpisRequestLogic.buildPayload(
        lines: [_line(1)],
        motivo: null,
        responsibleId: null,
        observations: ' ',
      );
      expect(p.containsKey('responsible_id'), isFalse);
      expect(p.containsKey('motivo'), isFalse);
      expect(p.containsKey('motivo_observations'), isFalse);
    });
  });

  group('extractErrorMessage', () {
    test('Staff not found → mensaje claro', () {
      expect(
          EpisRequestLogic.extractErrorMessage(
              {'success': false, 'message': 'Staff not found'}),
          contains('ficha de trabajador'));
    });

    test('errors de validación', () {
      expect(
          EpisRequestLogic.extractErrorMessage({
            'errors': {
              'details': ['Debe indicar al menos un EPI en la solicitud.']
            }
          }),
          'Debe indicar al menos un EPI en la solicitud.');
    });

    test('message genérico', () {
      expect(
          EpisRequestLogic.extractErrorMessage(
              {'message': 'Debe seleccionar un responsable de aprobación.'}),
          'Debe seleccionar un responsable de aprobación.');
    });
  });

  group('mis solicitudes', () {
    final req = {
      'id': 51,
      'statusId': 6,
      'quantity': 1,
      'dayRequest': '2026-11-06 00:00:00',
      'epi_summary': 'Casco - Blanco (×1)',
      'status': {'id': 6, 'name': 'Recibido'},
      'epi': {'alt_name': 'Casco - Blanco'},
      'batch_lines': [
        {
          'id': 51,
          'epi_name': 'Casco - Blanco',
          'quantity': 1,
          'status': 'Recibido'
        }
      ],
    };

    test('estado y tipo', () {
      expect(EpisRequestLogic.statusName(req), 'Recibido');
      expect(EpisRequestLogic.statusKind(req), EpisStatusKind.done);
      expect(
          EpisRequestLogic.statusKind({'statusId': 1}), EpisStatusKind.pending);
      expect(EpisRequestLogic.statusKind({'statusId': 5}),
          EpisStatusKind.rejected);
      expect(
          EpisRequestLogic.statusKind({
            'status': {'name': 'Pendiente de más información'}
          }),
          EpisStatusKind.info);
    });

    test('resumen y líneas', () {
      expect(EpisRequestLogic.summary(req), 'Casco - Blanco (×1)');
      expect(EpisRequestLogic.batchLines(req).single['epi_name'],
          'Casco - Blanco');
      final sinLote = Map.of(req)..remove('batch_lines');
      expect(EpisRequestLogic.batchLines(sinLote).single['status'], 'Recibido');
    });

    test('fecha', () {
      expect(EpisRequestLogic.formatDate('2026-11-06 00:00:00'), '06/11/2026');
      expect(EpisRequestLogic.formatDate('x'), 'x');
    });
  });
}
