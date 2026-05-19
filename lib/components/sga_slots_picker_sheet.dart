import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaSlotsPickerSheet extends StatefulWidget {
  final dynamic warehouseId;
  final dynamic excludeSlotId;
  final String fetchingSlots;

  const SgaSlotsPickerSheet({
    super.key,
    required this.warehouseId,
    required this.fetchingSlots,
    this.excludeSlotId,
  });

  @override
  State<SgaSlotsPickerSheet> createState() => _SgaSlotsPickerSheetState();
}

class _SgaSlotsPickerSheetState extends State<SgaSlotsPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<dynamic> _slots = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final buf = StringBuffer(
          // api/v1/sga/location/slots/dependency/return/
          widget.fetchingSlots);
      if (_searchCtrl.text.trim().isNotEmpty) {
        buf.write(
            '&search=${Uri.encodeQueryComponent(_searchCtrl.text.trim())}');
      }
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: buf.toString(),
        loader: false,
      );
      final pagination = res is Map ? res['data'] : null;
      final List data = (pagination is Map && pagination['data'] is List)
          ? pagination['data']
          : (res is Map && res['data'] is List ? res['data'] : []);
      if (mounted) setState(() => _slots = data);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleSlots = _slots
        .where((s) =>
            widget.excludeSlotId == null ||
            (s as Map)['id'] != widget.excludeSlotId)
        .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Seleccionar ubicación',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Buscar por código',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                          _fetch();
                        },
                      )
                    : null,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                isDense: true,
              ),
              onChanged: (v) {
                setState(() {});
                _debounce?.cancel();
                _debounce = Timer(const Duration(seconds: 3), _fetch);
              },
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (visibleSlots.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                    child: Text('Sin resultados',
                        style: TextStyle(color: Colors.grey))),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.4),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: visibleSlots.length,
                  itemBuilder: (ctx, i) {
                    final slot = visibleSlots[i] as Map;
                    final code = slot['code']?.toString() ?? '';
                    final denominacion = slot['denominacion']?.toString() ?? '';
                    final nave = slot['nave']?.toString() ?? '';
                    final pasillo = slot['pasillo']?.toString() ?? '';
                    final altura = slot['altura']?.toString() ?? '';
                    final profundidad = slot['profundidad']?.toString() ?? '';
                    return GestureDetector(
                      onTap: () => Navigator.of(context).pop(slot),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: Colors.grey.shade200),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.04),
                                blurRadius: 6,
                                offset: const Offset(0, 2)),
                          ],
                        ),
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (code.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  code,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            if (denominacion.isNotEmpty)
                              Text(denominacion,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                if (nave.isNotEmpty)
                                  _SlotChip(label: 'Nave', value: nave),
                                if (pasillo.isNotEmpty)
                                  _SlotChip(label: 'Pasillo', value: pasillo),
                                if (altura.isNotEmpty)
                                  _SlotChip(label: 'Altura', value: altura),
                                if (profundidad.isNotEmpty)
                                  _SlotChip(
                                      label: 'Profundidad', value: profundidad),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  final String label;
  final String value;

  const _SlotChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 11.5, color: Colors.black87),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
                fontWeight: FontWeight.w500, color: Colors.black54),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
