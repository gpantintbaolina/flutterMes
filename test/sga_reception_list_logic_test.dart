/// Tests unitarios para [SgaReceptionListLogic].
///
/// Cubre: traducción de estados, detección de daños de embalaje,
/// formateo de líneas de artículos y transformación completa del elemento.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_reception_list_logic.dart';

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // formatStatus
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionListLogic.formatStatus', () {
    test('pending → Pendiente', () {
      expect(SgaReceptionListLogic.formatStatus('pending'), 'Pendiente');
    });

    test('partial → Parcial', () {
      expect(SgaReceptionListLogic.formatStatus('partial'), 'Parcial');
    });

    test('processed → Procesado', () {
      expect(SgaReceptionListLogic.formatStatus('processed'), 'Procesado');
    });

    test('estado desconocido devuelve cadena vacía', () {
      expect(SgaReceptionListLogic.formatStatus('unknown'), '');
    });

    test('null devuelve cadena vacía', () {
      expect(SgaReceptionListLogic.formatStatus(null), '');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // hasPackagingDamage
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionListLogic.hasPackagingDamage', () {
    test('imagesReport "[]" → No', () {
      expect(SgaReceptionListLogic.hasPackagingDamage('[]'), 'No');
    });

    test('imagesReport con contenido → Sí', () {
      expect(
          SgaReceptionListLogic.hasPackagingDamage('["foto1.jpg"]'), 'Sí');
    });

    test('imagesReport null → Sí (distinto de "[]")', () {
      expect(SgaReceptionListLogic.hasPackagingDamage(null), 'Sí');
    });

    test('imagesReport cadena vacía → Sí', () {
      expect(SgaReceptionListLogic.hasPackagingDamage(''), 'Sí');
    });

    test('imagesReport lista vacía real → Sí (no es la cadena "[]")', () {
      expect(SgaReceptionListLogic.hasPackagingDamage([]), 'Sí');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // formatLines
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionListLogic.formatLines', () {
    test('null → Sin artículos', () {
      expect(SgaReceptionListLogic.formatLines(null), 'Sin artículos');
    });

    test('lista vacía → cadena vacía (join de lista vacía)', () {
      expect(SgaReceptionListLogic.formatLines([]), '');
    });

    test('una línea formatea correctamente', () {
      final lines = [
        {'short_desc': 'Cemento', 'quantity_validated': 5}
      ];
      expect(
        SgaReceptionListLogic.formatLines(lines),
        '- Cemento (Cantidad: 5)',
      );
    });

    test('múltiples líneas se separan con salto de línea', () {
      final lines = [
        {'short_desc': 'Cemento', 'quantity_validated': 5},
        {'short_desc': 'Arena', 'quantity_validated': 10},
      ];
      expect(
        SgaReceptionListLogic.formatLines(lines),
        '- Cemento (Cantidad: 5)\n- Arena (Cantidad: 10)',
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // formatElement
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionListLogic.formatElement', () {
    test('transforma elemento completo correctamente', () {
      final element = {
        'id': 42,
        'id_albaran': 'ALB-001',
        'status': 'pending',
        'images_report': '[]',
        'lines': [
          {'short_desc': 'Tubo PVC', 'quantity_validated': 3}
        ],
      };
      final result = SgaReceptionListLogic.formatElement(element);

      expect(result['gp_id'], 42);
      expect(result['Albaran'], 'ALB-001');
      expect(result['Estado'], 'Pendiente');
      expect(result['Daños de empaque'], 'No');
      expect(result['Artículos'], '- Tubo PVC (Cantidad: 3)');
    });

    test('id ausente → gp_id es cadena vacía', () {
      final element = {
        'id_albaran': 'ALB-002',
        'status': 'partial',
        'images_report': '["foto.jpg"]',
        'lines': null,
      };
      final result = SgaReceptionListLogic.formatElement(element);

      expect(result['gp_id'], '');
      expect(result['Estado'], 'Parcial');
      expect(result['Daños de empaque'], 'Sí');
      expect(result['Artículos'], 'Sin artículos');
    });

    test('status desconocido → Estado vacío', () {
      final element = {
        'id': 1,
        'id_albaran': 'ALB-003',
        'status': 'archived',
        'images_report': '[]',
        'lines': null,
      };
      final result = SgaReceptionListLogic.formatElement(element);
      expect(result['Estado'], '');
    });
  });
}
