import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/audio_player_page.dart';
import 'package:flutter_application_1/pages/up_pdfs_page.dart';

class ScaffoldComponent extends StatefulWidget {
  const ScaffoldComponent({super.key});

  @override
  State<ScaffoldComponent> createState() => _ScaffoldComponentState();
}

class _ScaffoldComponentState extends State<ScaffoldComponent> {
  int _selectedIndex = 0;
  Widget widgetPresent = const AudioPlayerPage();
  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
      switch (index) {
        case 0:
          widgetPresent = const AudioPlayerPage();
        case 1:
          widgetPresent = const UpPdfsPage();
        // case 2:
        //   widgetPresent = const AddServiceView();
        //   break;
        // case 3:
        //   widgetPresent = const ProfileClientView();
        //   break;

        default:
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widgetPresent,
      bottomNavigationBar: BottomNavigationBar(
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home),
              label: '',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.file_upload),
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
          unselectedItemColor: Colors.grey,
          currentIndex: _selectedIndex,
          onTap: _onItemTapped),
    );
  }
}
