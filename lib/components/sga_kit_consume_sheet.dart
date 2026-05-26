import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaKitConsumeSheet extends StatefulWidget {
  final Map kitStock;

  const SgaKitConsumeSheet({super.key, required this.kitStock});

  @override
  State<SgaKitConsumeSheet> createState() => _SgaKitConsumeSheetState();
}

class _SgaKitConsumeSheetState extends State<SgaKitConsumeSheet> {
  int _quantity = 1;
  bool _saving = false;

  int get _maxQty =>
      ((widget.kitStock['quantity'] as num?) ?? 1).toInt();

  bool get _isIncomplete => widget.kitStock['is_incomplete'] == true;

  String? get _quantityError {
    if (_quantity <= 0) return 'Debe ser mayor que 0';
    if (_quantity > _maxQty) return 'Máximo disponible: $_maxQty';
    return null;
  }

  Future<void> _submit() async {
    if (_quantityError != null || _isIncomplete) return;
    setState(() => _saving = true);
    try {
      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/kits/stock/consume',
        jsonData: {
          'kit_stock_id': widget.kitStock['id'],
          'quantity': _quantity,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Kit consumido correctamente'));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.toString()));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kit = (widget.kitStock['kit'] as Map?) ?? {};
    final kitName = widget.kitStock['kit_name']?.toString() ??
        kit['name']?.toString() ??
        '—';
    final remaining = _maxQty - _quantity;
    final showSummary = _quantity > 0 && _quantityError == null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHero(kitName),
        Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Alerta kit incompleto
              if (_isIncomplete) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    border: Border.all(color: Colors.red.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline,
                          size: 18, color: Colors.red.shade700),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                                fontSize: 12, color: Colors.red.shade900),
                            children: const [
                              TextSpan(
                                  text: 'No se puede consumir. ',
                                  style: TextStyle(fontWeight: FontWeight.w700)),
                              TextSpan(
                                  text:
                                      'Este kit está incompleto — tiene artículos extraídos pendientes de reponer. Usa la acción '),
                              TextSpan(
                                  text: 'Reparar kit',
                                  style: TextStyle(fontWeight: FontWeight.w700)),
                              TextSpan(text: ' primero para devolverlos.'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Campo cantidad
              const Text('Unidades a consumir *',
                  style: TextStyle(fontSize: 12, color: Colors.black54)),
              const SizedBox(height: 6),
              TextFormField(
                initialValue: '$_quantity',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                enabled: !_isIncomplete,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  isDense: true,
                  errorText: _quantityError,
                ),
                onChanged: (v) {
                  final n = int.tryParse(v);
                  if (n != null) setState(() => _quantity = n);
                },
              ),
              const SizedBox(height: 4),
              Text('Disponibles: $_maxQty',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),

              // Resumen
              if (showSummary) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFBFC),
                    border: Border.all(color: const Color(0xFFEEF2F7)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      _SummaryRow(
                        label: 'Kits a consumir',
                        value: '$_quantity',
                        chipColor: Colors.red.shade100,
                      ),
                      const SizedBox(height: 6),
                      _SummaryRow(
                        label: 'Kits restantes',
                        value: '$remaining',
                        chipColor: remaining > 0
                            ? const Color(0xFFB2DFDB)
                            : Colors.grey.shade200,
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),
            ],
          ),
        ),
        _buildFooter(),
      ],
    );
  }

  Widget _buildHero(String kitName) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        gradient:
            LinearGradient(colors: [Color(0xFFC62828), Color(0xFFEF5350)]),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.check_circle_outline,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('CONSUMIR KIT',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white70,
                        letterSpacing: 1.0)),
                Text(kitName,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white),
                    overflow: TextOverflow.ellipsis),
                const Text(
                    'Los componentes restantes no se recuperan al stock',
                    style: TextStyle(fontSize: 11, color: Colors.white70)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white70, size: 18),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    final canSubmit =
        !_saving && _quantityError == null && !_isIncomplete;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        color: Color(0xFFF8FAFC),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: canSubmit ? _submit : null,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_circle_outline, size: 16),
            label: const Text('Consumir'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color chipColor;

  const _SummaryRow({
    required this.label,
    required this.value,
    required this.chipColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: chipColor,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(value,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
