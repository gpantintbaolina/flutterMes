import 'dart:async';

import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

Future<bool> isNfcAvailable() async {
  return await NfcManager.instance.isAvailable();
}

Future<bool> startNfcSession({
  required Future<void> Function(NfcTag) onDiscovered,
  Function(String)? onError,
}) async {
  try {
    await NfcManager.instance.startSession(
      onDiscovered: onDiscovered,
      pollingOptions: {NfcPollingOption.iso14443},
    );
    return true;
  } catch (e) {
    if (onError != null) {
      onError(e.toString());
    }
    return false;
  }
}

Future<String?> tagToRead() async {
  final completer = Completer<String?>();
  await NfcManager.instance.startSession(
    pollingOptions: {NfcPollingOption.iso14443},
    onDiscovered: (NfcTag tag) async {
      try {
        // En tu imagen de Locals se ve que 'tag' tiene una propiedad 'id'
        // Extraemos esos bytes directamente.
        final mifareClassic = MifareClassicAndroid.from(tag);
        final id = mifareClassic!.tag.id;
        print('NDEF data: ${id}');
        final String tagIdString01 = id
            .map((e) => e
                .toRadixString(16)
                .padLeft(2, '0')) // Convierte cada byte a Hex de 2 dígitos
            .join(':') // Los une con dos puntos (opcional)
            .toUpperCase(); // Lo pone en mayúsculas
        if (!completer.isCompleted) {
          completer.complete(tagIdString01);
        }
        await NfcManager.instance.stopSession();
        print('Tag ID: $tagIdString01');
      } catch (e) {
        print("Error: $e");
        await NfcManager.instance.stopSession();
        if (!completer.isCompleted) {
          completer.completeError(e);
        }
      }
    },
  );
  return await completer.future;
}

/// Starts a session and stops as soon as the first valid MIFARE Classic block
/// is read.  Returns the 16-byte payload or `null` if the card could not
/// be authenticated.
// Future<List<int>?> readMifareBlockOnce({
//   required int blockNumber,
//   List<int>? key,
//   bool useKeyA = true,
//   Function(String)? onError,
// }) async {
//   List<int>? payload;

//   await startNfcSession(
//     onDiscovered: (tag) async {
//       try {
//         payload = await readMifareBlock(
//           tag: tag,
//           blockNumber: blockNumber,
//           key: key,
//           useKeyA: useKeyA,
//         );
//       } finally {
//         await NfcManager.instance.stopSession();
//       }
//     },
//     onError: onError,
//   );

//   return payload;
// }
