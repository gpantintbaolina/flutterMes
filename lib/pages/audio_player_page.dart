import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class AudioPlayerPage extends StatefulWidget {
  const AudioPlayerPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _AudioPlayerPageState createState() => _AudioPlayerPageState();
}

class _AudioPlayerPageState extends State<AudioPlayerPage> {
  // AudioPlayerPage _player = AudioPlayerPage();
  double currentSeg = 0;

  @override
  Widget build(BuildContext context) {
    Color background = Theme.of(context).colorScheme.background;
    Color primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: const BaseAppBar(),
      body: Container(
        height: MediaQuery.of(context).size.height,
        width: MediaQuery.of(context).size.width,
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(color: background),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              height: 336,
              width: 352,
              // padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(color: primary),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  TextSingleComponent(
                    size: 26,
                    textContent: 'Audio prueba',
                    fontWeight: FontWeight.bold,
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: 4.0),
                    child: TextSingleComponent(
                      size: 16,
                      textContent: 'Subtitulo',
                      fontWeight: FontWeight.bold,
                      colorString: Color.fromARGB(255, 184, 184, 184),
                    ),
                  )
                ],
              ),
            ),
            SizedBox(
              width: 352,
              child: CupertinoSlider(
                  value: currentSeg,
                  min: 0,
                  max: 5,
                  onChanged: (a) {
                    print(a);
                    setState(() {
                      currentSeg = a;
                    });
                  }),
            ),
          ],
        ),
      ),
    );
  }
}
