import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/notifications_page.dart';
import 'package:flutter_application_1/provider/notification_provider.dart';
import 'package:provider/provider.dart';

class NotificationBellComponent extends StatefulWidget {
  final Color color;
  const NotificationBellComponent({super.key, required this.color});

  @override
  State<NotificationBellComponent> createState() =>
      _NotificationBellComponentState();
}

class _NotificationBellComponentState extends State<NotificationBellComponent>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;
  NotificationProvider? _notifProvider;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _notifProvider?.removeListener(_onProviderChange);
    _notifProvider = Provider.of<NotificationProvider>(context, listen: false);
    _notifProvider!.addListener(_onProviderChange);
  }

  void _onProviderChange() {
    if (!mounted) return;
    if (_notifProvider?.badgeState == NotificationBadgeState.notify &&
        !_controller.isAnimating) {
      _controller.repeat(reverse: true);
      Future.delayed(const Duration(milliseconds: 3200), () {
        if (mounted) {
          _controller.stop();
          _controller.value = 0.0;
        }
      });
    } else if (_notifProvider?.badgeState != NotificationBadgeState.notify) {
      if (_controller.isAnimating) {
        _controller.stop();
        _controller.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _notifProvider?.removeListener(_onProviderChange);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationProvider>(
      builder: (context, provider, _) {
        final count = provider.unreadCount;
        final showBadge = count > 0;
        final badgeText = count >= 10 ? '9+' : count.toString();

        return Stack(
          alignment: Alignment.center,
          children: [
            ScaleTransition(
              scale: _scaleAnim,
              child: IconButton(
                icon: Icon(Icons.notifications_outlined, color: widget.color),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationsPage(),
                  ),
                ),
              ),
            ),
            if (showBadge)
              Positioned(
                top: 8,
                right: 8,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints:
                        const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      badgeText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
