/// Pantalla de confirmación que se muestra al terminar una operación de
/// ubicaciones SGA (movimiento interno o cross docking).
///
/// Sustituye al SnackBar que se usaba antes: en una PDA de almacén el SnackBar
/// desaparece solo y el operario se queda sin saber si la operación llegó a
/// registrarse. Aquí el cierre es explícito y queda el resumen a la vista.
library;

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';

/// Qué eligió el operario al cerrar la pantalla de éxito.
enum SgaLocationSuccessAction {
  /// Encadenar otra operación del mismo tipo sin salir del formulario.
  newOperation,

  /// Salir del formulario.
  exit,
}

class SgaLocationSuccessPage extends StatelessWidget {
  /// Título grande bajo el check. P.ej. «Traslado interno completado».
  final String title;

  /// Frase de apoyo bajo el título.
  final String message;

  /// Resumen de lo registrado, en pares etiqueta/valor. Las entradas con valor
  /// vacío no se pintan, para no dejar filas con guiones.
  final List<MapEntry<String, String>> details;

  /// Texto del botón principal. Si es `null` no se ofrece encadenar otra
  /// operación y solo queda salir.
  final String? newOperationLabel;

  const SgaLocationSuccessPage({
    super.key,
    required this.title,
    required this.message,
    this.details = const [],
    this.newOperationLabel,
  });

  /// Abre la pantalla y devuelve la acción elegida. Devuelve
  /// [SgaLocationSuccessAction.exit] si el operario sale por el botón de
  /// retroceso del sistema.
  static Future<SgaLocationSuccessAction> show(
    BuildContext context, {
    required String title,
    required String message,
    List<MapEntry<String, String>> details = const [],
    String? newOperationLabel,
  }) async {
    final result = await Navigator.of(context).push<SgaLocationSuccessAction>(
      MaterialPageRoute(
        builder: (_) => SgaLocationSuccessPage(
          title: title,
          message: message,
          details: details,
          newOperationLabel: newOperationLabel,
        ),
      ),
    );
    return result ?? SgaLocationSuccessAction.exit;
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final visibleDetails =
        details.where((d) => d.value.trim().isNotEmpty).toList();

    // La operación ya está registrada: volver atrás llevaría al formulario a
    // medio rellenar. El botón de retroceso equivale a salir.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(SgaLocationSuccessAction.exit);
      },
      child: ScaffoldGetAssetsComponent(
        codeTitle: 'Operación completada',
        goBack: false,
        widgetList: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Column(
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle,
                      color: Colors.green, size: 72),
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
                  textAlign: TextAlign.center,
                ),
                if (visibleDetails.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.grey.shade200),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < visibleDetails.length; i++) ...[
                          if (i > 0)
                            Divider(height: 18, color: Colors.grey.shade200),
                          _DetailRow(
                            label: visibleDetails[i].key,
                            value: visibleDetails[i].value,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                if (newOperationLabel != null) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.of(context)
                          .pop(SgaLocationSuccessAction.newOperation),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(newOperationLabel!),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context)
                        .pop(SgaLocationSuccessAction.exit),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Salir'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirmación de un único traslado interno.
///
/// El traslado interno se guarda artículo a artículo, así que aquí no encaja la
/// pantalla completa de [SgaLocationSuccessPage]: cortaría el flujo en cada
/// guardado. Pero el SnackBar que había antes se lo perdían los operarios, así
/// que se usa un diálogo con el mismo lenguaje visual — check verde y tarjeta
/// de resumen — que hay que cerrar a mano.
class SgaLocationMoveDialog extends StatelessWidget {
  final String title;
  final List<MapEntry<String, String>> details;

  const SgaLocationMoveDialog({
    super.key,
    required this.title,
    this.details = const [],
  });

  static Future<void> show(
    BuildContext context, {
    String title = 'Traslado realizado',
    List<MapEntry<String, String>> details = const [],
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => SgaLocationMoveDialog(title: title, details: details),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleDetails =
        details.where((d) => d.value.trim().isNotEmpty).toList();

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_circle, color: Colors.green, size: 44),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          if (visibleDetails.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border.all(color: Colors.grey.shade200),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  for (int i = 0; i < visibleDetails.length; i++) ...[
                    if (i > 0)
                      Divider(height: 16, color: Colors.grey.shade200),
                    _DetailRow(
                      label: visibleDetails[i].key,
                      value: visibleDetails[i].value,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Continuar'),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
