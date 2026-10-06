import 'dart:io';

import 'package:android_id/android_id.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Identidad del teléfono físico, independiente del usuario logueado.
///
/// - [deviceId]: ANDROID_ID en Android (estable entre reinstalaciones, solo
///   cambia con reset de fábrica) o identifierForVendor en iOS. Si no se
///   puede obtener, se usa [installationId].
/// - [installationId]: UUID generado en la primera ejecución. Se pierde al
///   reinstalar o borrar datos; sirve de respaldo y para detectar reinstalaciones.
///
/// No requiere permisos (no usa IMEI ni número de serie).
class DeviceIdentity {
  static const _installationKey = 'telemetryInstallationId';

  final String deviceId;
  final String installationId;
  final String platform;
  final String brand;
  final String model;
  final String osVersion;
  final String appVersion;

  const DeviceIdentity({
    required this.deviceId,
    required this.installationId,
    required this.platform,
    required this.brand,
    required this.model,
    required this.osVersion,
    required this.appVersion,
  });

  static Future<DeviceIdentity> load() async {
    final pref = await SharedPreferences.getInstance();
    var installationId = pref.getString(_installationKey);
    if (installationId == null || installationId.isEmpty) {
      installationId = const Uuid().v4();
      await pref.setString(_installationKey, installationId);
    }

    String? deviceId;
    var platform = Platform.operatingSystem;
    var brand = '';
    var model = '';
    var osVersion = Platform.operatingSystemVersion;
    try {
      final info = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        deviceId = await const AndroidId().getId();
        final android = await info.androidInfo;
        brand = android.manufacturer;
        model = android.model;
        osVersion = 'Android ${android.version.release} (SDK ${android.version.sdkInt})';
      } else if (Platform.isIOS) {
        final ios = await info.iosInfo;
        deviceId = ios.identifierForVendor;
        brand = 'Apple';
        model = ios.utsname.machine;
        osVersion = '${ios.systemName} ${ios.systemVersion}';
      }
    } catch (_) {
      // Si falla el plugin seguimos con el installationId como identificador.
    }

    var appVersion = '';
    try {
      final pkg = await PackageInfo.fromPlatform();
      appVersion = '${pkg.version}+${pkg.buildNumber}';
    } catch (_) {}

    return DeviceIdentity(
      deviceId: (deviceId == null || deviceId.isEmpty) ? installationId : deviceId,
      installationId: installationId,
      platform: platform,
      brand: brand,
      model: model,
      osVersion: osVersion,
      appVersion: appVersion,
    );
  }

  Map<String, dynamic> toJson() => {
        'device_id': deviceId,
        'installation_id': installationId,
        'platform': platform,
        'brand': brand,
        'model': model,
        'os_version': osVersion,
        'app_version': appVersion,
      };
}
