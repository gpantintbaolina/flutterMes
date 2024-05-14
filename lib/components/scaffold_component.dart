import 'package:flutter/material.dart';
import 'package:flutter_application_1/hooks/return_page.dart';
import 'package:flutter_application_1/pages/dashboard.dart';
import 'package:flutter_application_1/pages/list_services_page.dart';
import 'package:flutter_application_1/provider/history_provider.dart';
import 'package:provider/provider.dart';

class ScaffoldComponent extends StatefulWidget {
  final int pageIndex;
  const ScaffoldComponent({super.key, required this.pageIndex});

  @override
  State<ScaffoldComponent> createState() => _ScaffoldComponentState();
}

class _ScaffoldComponentState extends State<ScaffoldComponent> {
  int _selectedIndex = 0;
  Widget widgetPresent = const DashboardPage();
  void _onItemTapped(
      int index, HistoryLogProvider history, BuildContext context) {
    setState(() {
      _selectedIndex = index;
      switcherWiget(index, context);
    });
  }

  switcherWiget(index, BuildContext context) {
    switch (index) {
      case 1:
        pushingHistory(context, '/auth/dashboard/1');
        widgetPresent = const ListServicesPage();
      default:
        pushingHistory(context, '/auth/dashboard/0');
        widgetPresent = const DashboardPage();
    }
  }

  @override
  void initState() {
    super.initState();
    setState(() {
      switcherWiget(widget.pageIndex, context);
      _selectedIndex = widget.pageIndex;
    });
    // WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
    //   getMyServices(context);
    // });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<HistoryLogProvider>(builder: (context2, value2, child2) {
      return Scaffold(
        body: widgetPresent,
        bottomNavigationBar: BottomNavigationBar(
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home),
                label: '',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.list_outlined),
                label: '',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.chat_outlined),
                label: '',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person),
                label: '',
              ),
            ],
            unselectedItemColor: Theme.of(context).colorScheme.outline,
            currentIndex: _selectedIndex,
            onTap: (id) {
              _onItemTapped(id, value2, context2);
            }),
      );
    });
  }
}
