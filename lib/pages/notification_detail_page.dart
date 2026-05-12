import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_frontend/app_notification.dart';
import 'package:flutter_application_1/provider/notification_provider.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:provider/provider.dart';

class NotificationDetailPage extends StatefulWidget {
  final AppNotification notification;
  const NotificationDetailPage({super.key, required this.notification});

  @override
  State<NotificationDetailPage> createState() =>
      _NotificationDetailPageState();
}

class _NotificationDetailPageState extends State<NotificationDetailPage> {
  AppNotification? _detail;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchDetail();
  }

  Future<void> _fetchDetail() async {
    final detail = await Provider.of<NotificationProvider>(context, listen: false)
        .getDetail(widget.notification.id);
    if (mounted) {
      setState(() {
        _detail = detail;
        _loading = false;
      });
    }
  }

  String _attachmentUrl(String path) {
    final tenantUrl =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    return '$tenantUrl$path';
  }

  @override
  Widget build(BuildContext context) {
    final notif = _detail ?? widget.notification;
    return Scaffold(
      appBar: AppBar(title: const Text('Notificación')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notif.title,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatDate(notif.createdAt),
                    style: TextStyle(
                        color: Colors.grey.shade600, fontSize: 12),
                  ),
                  const Divider(height: 24),
                  if (notif.messageHtml != null &&
                      notif.messageHtml!.isNotEmpty)
                    Html(data: notif.messageHtml!)
                  else if (notif.description != null &&
                      notif.description!.isNotEmpty)
                    Text(notif.description!)
                  else
                    const Text('Sin contenido'),
                  if (notif.attachment != null) ...[
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: () {
                        // TODO: open/download attachment
                        // _attachmentUrl(notif.attachment!) contains the full URL
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  'Adjunto: ${_attachmentUrl(notif.attachment!)}')),
                        );
                      },
                      icon: const Icon(Icons.attachment),
                      label: const Text('Ver adjunto'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')}/'
        '${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }
}
