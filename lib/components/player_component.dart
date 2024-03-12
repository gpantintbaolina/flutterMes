import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class PlayerComponent extends StatefulWidget {
  const PlayerComponent({super.key});

  @override
  State<PlayerComponent> createState() => _PlayerComponentState();
}

class _PlayerComponentState extends State<PlayerComponent> {
  final player = AudioPlayer();
  playing() async {
    await player.setUrl(// Load a URL
        'https://foo.com/bar.mp3'); // Schemes: (https: | file: | asset: )
    player.play(); // Play without waiting for completion
    await player.play(); // Play while waiting for completion
    await player.pause(); // Pause but remain ready to play
    // await player.seek(Duration(second: 10)); // Jump to the 10 second position
    await player.setSpeed(2.0); // Twice as fast
    await player.setVolume(0.5); // Half as loud
    await player.stop(); // Stop and free resources
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return const Placeholder();
  }
}
