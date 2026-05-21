import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart' show BaseAppBar;
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaInventorySubmitResult extends StatefulWidget {
  final int taskId;
  final Map<String, dynamic> submitResponse;

  const SgaInventorySubmitResult({
    super.key,
    required this.taskId,
    required this.submitResponse,
  });

  @override
  State<SgaInventorySubmitResult> createState() =>
      _SgaInventorySubmitResultState();
}

class _SgaInventorySubmitResultState extends State<SgaInventorySubmitResult> {
  late bool _taskCompleted;
  late int? _adjustmentRequestId;
  InventoryProgress? _progress;
  bool _loadingProgress = false;

  @override
  void initState() {
    super.initState();
    _taskCompleted = widget.submitResponse['task_completed'] == true;
    _adjustmentRequestId =
        widget.submitResponse['adjustment_request_id'] as int?;
    if (!_taskCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetchProgress());
    }
  }

  Future<void> _fetchProgress() async {
    if (!mounted) return;
    setState(() => _loadingProgress = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/inventory-tasks/${widget.taskId}/progress',
        loader: false,
      );
      if (!mounted) return;
      final data = (res is Map && res['data'] is Map)
          ? Map<String, dynamic>.from(res['data'] as Map)
          : <String, dynamic>{};
      setState(() {
        _progress = InventoryProgress.fromJson(data);
        _taskCompleted =
            _progress!.totalSubmitted >= _progress!.totalAssigned &&
                _progress!.totalAssigned > 0;
        _loadingProgress = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loadingProgress = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError(errorMessage(e)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingProgress = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError(e.toString()));
    }
  }

  Widget _buildCompleted() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 72),
            const SizedBox(height: 16),
            const Text(
              '¡Tarea completada!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Todos los operarios han enviado sus conteos.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
            if (_adjustmentRequestId != null) ...[
              const SizedBox(height: 8),
              Text(
                'Solicitud de ajuste #$_adjustmentRequestId creada — pendiente de aprobación.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.outline, fontSize: 13),
              ),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                int count = 0;
                Navigator.of(context).popUntil((_) => count++ >= 2);
              },
              child: const Text('Volver al listado'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgress() {
    if (_loadingProgress && _progress == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final progress = _progress;
    final submitted = progress?.totalSubmitted ?? 0;
    final total = progress?.totalAssigned ?? 0;
    final pending = total - submitted;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Icon(Icons.check_circle_outline,
                  color: Colors.blue, size: 48),
              const SizedBox(height: 12),
              const Text(
                'Conteos enviados',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Esperando a $pending operario${pending == 1 ? '' : 's'} más.',
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: total > 0 ? submitted / total : 0,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 4),
              Text(
                '$submitted / $total operarios han enviado',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        if (progress != null) ...[
          if (progress.submittedUsers.isNotEmpty) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.done_all, size: 16, color: Colors.green),
                  const SizedBox(width: 6),
                  Text('Enviados (${progress.submittedUsers.length})',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            ...progress.submittedUsers.map((u) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.person, size: 20),
                  title: Text(u['name']?.toString() ?? ''),
                  trailing: Text(
                    _formatTimestamp(u['submitted_at']?.toString()),
                    style: const TextStyle(fontSize: 11),
                  ),
                )),
          ],
          if (progress.pendingUsers.isNotEmpty) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_empty,
                      size: 16, color: Colors.orange),
                  const SizedBox(width: 6),
                  Text('Pendientes (${progress.pendingUsers.length})',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            ...progress.pendingUsers.map((u) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.person_outline, size: 20),
                  title: Text(u['name']?.toString() ?? ''),
                )),
          ],
        ],
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                int count = 0;
                Navigator.of(context).popUntil((_) => count++ >= 2);
              },
              icon: _loadingProgress
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh),
              label: const Text('Actualizar'),
            ),
          ),
        ),
      ],
    );
  }

  String _formatTimestamp(String? ts) {
    if (ts == null) return '';
    try {
      final dt = DateTime.parse(ts).toLocal();
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return ts;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BaseAppBar(
        titleCode: 'Inventario — Enviado',
        goBackBool: false,
      ),
      body: _taskCompleted
          ? _buildCompleted()
          : SingleChildScrollView(child: _buildProgress()),
    );
  }
}
