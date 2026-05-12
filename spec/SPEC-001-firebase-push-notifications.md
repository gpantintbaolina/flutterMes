---
id: SPEC-001
title: Implementar servicio de Firebase Push Notifications
created_at: 2026-05-11T10:00:00
status: draft
---

# SPEC-001: Implementar servicio de Firebase Push Notifications

## Descripción

Implementar el servicio completo de notificaciones push mediante Firebase Cloud Messaging (FCM) para que las notificaciones lleguen en los tres estados posibles de la aplicación:

- **Foreground**: app abierta y visible → mostrar notificación local con `flutter_local_notifications`
- **Background**: app en segundo plano → FCM la entrega al sistema operativo automáticamente
- **Terminated**: app cerrada → FCM lanza la app y esta debe navegar al destino correcto al abrirse

Adicionalmente, el token FCM del dispositivo debe registrarse en el backend del tenant activo para que el servidor pueda enviar notificaciones dirigidas al usuario autenticado.

---

## Contexto y Motivación

El proyecto ya tiene los paquetes `firebase_core` y `firebase_messaging` en `pubspec.yaml` y la infraestructura de Android Gradle (`google-services` plugin + BOM) configurada. Sin embargo, ninguna de las piezas de código está activa: `Firebase.initializeApp()` está comentado en `main.dart`, el servicio `NotificationFirebase` en `lib/services/firebase_notifications.dart` es un esqueleto incompleto con un error estructural crítico (el background handler está como método de instancia, cuando FCM exige que sea una función de nivel superior), y el método `handleNotification()` en `dashboard.dart` está completamente comentado.

Esta funcionalidad es transversal a todos los módulos (GMAO, CAE, SGA, EPIS, STAFF) y permite que el servidor notifique al usuario de eventos críticos: órdenes de trabajo asignadas, alertas de stock, vencimientos de permisos de acceso, etc.

---

## Análisis Técnico

### Diagnóstico del estado actual

| Elemento | Estado | Notas |
|---|---|---|
| `firebase_core` en pubspec | ✅ listo | v3.8.1 |
| `firebase_messaging` en pubspec | ✅ listo | v15.1.6 |
| `flutter_local_notifications` en pubspec | ❌ falta | Necesario para foreground |
| `google-services.json` (Android) | ✅ existe | `android/app/google-services.json` |
| Plugin `com.google.gms.google-services` en Gradle | ✅ aplicado | `android/app/build.gradle` línea 5 |
| Firebase BOM en Gradle | ✅ aplicado | `firebase-bom:33.1.1` |
| `firebase_options.dart` | ❌ falta | Requiere FlutterFire CLI |
| `Firebase.initializeApp()` en main.dart | ❌ comentado | Líneas 19-22 |
| `GoogleService-Info.plist` (iOS) | ❌ falta | Configuración manual en Xcode |
| `AppDelegate.swift` | ⚠️ incompleto | Sin `UNUserNotificationCenterDelegate` |
| `handleBackgroundMessage` en dashboard.dart | ⚠️ mal ubicado | Es top-level pero vacío, debe estar en el servicio |
| Token enviado al backend | ❌ comentado | Endpoint identificado: `PATCH api/v1/auths2/users/token` |

### Error crítico: Background handler

FCM requiere que el handler de background sea una función **top-level** de Dart (no un método de clase) anotada con `@pragma('vm:entry-point')`, porque se ejecuta en un isolate de Dart separado sin acceso al contexto de la app. El código actual en `firebase_notifications.dart` lo define como método de instancia → **nunca funcionará en background/terminated**.

```dart
// INCORRECTO — método de instancia
class NotificationFirebase {
  Future<void> handleBackgroundMessage(RemoteMessage message) async {}
}

// CORRECTO — función top-level
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}
```

### Flujo de tres estados

```
FOREGROUND
  FCM → onMessage stream → NotificationService → flutter_local_notifications → muestra banner

BACKGROUND
  FCM → sistema operativo → bandeja de notificaciones
  Usuario toca → onMessageOpenedApp stream → NavigationService → navega a ruta

TERMINATED
  FCM → sistema operativo (guarda mensaje)
  Usuario lanza app → Firebase.getInitialMessage() → NavigationService → navega a ruta
```

### Arquitectura multi-tenant

El token FCM debe registrarse en el tenant activo. El endpoint ya está identificado en el código comentado de `dashboard.dart` (línea 80-84):

```
PATCH api/v1/auths2/users/token
Body: { "token": "<fcm_token>" }
```

Implicaciones:
- El token debe enviarse **después** de que `SharedPreferencesProvider` esté inicializado (el tenant ya está disponible)
- Si el usuario hace logout, el token debería eliminarse del backend (o al menos el servidor debe ignorar tokens de usuarios no autenticados)
- Si el token se refresca (`onTokenRefresh`), debe re-enviarse al backend

### Navegación por notificación

El payload de la notificación debe incluir un campo `data.route` o `data.type` para determinar la navegación. El sistema de rutas del proyecto es `RoutesV2` en `lib/config/routes.dart` usando `Navigator.push()` con `CupertinoPageRoute`.

Para navegar desde el handler (donde no hay `BuildContext`), se necesita un `GlobalKey<NavigatorState>` que se pase al `MaterialApp` en `main.dart`.

### Canal de notificaciones Android

Android 8.0+ requiere un canal explícito (`NotificationChannel`). Debe crearse antes de mostrar cualquier notificación. Se añade en el `FlutterLocalNotificationsPlugin` y también en `AndroidManifest.xml` como metadato para que FCM lo use para notificaciones en background.

---

## Plan de Implementación

### Archivos a crear

- `lib/services/notification_service.dart` — servicio completo (reemplaza el esqueleto actual)
- `lib/firebase_options.dart` — opciones generadas por FlutterFire CLI (ver Tareas de Configuración)

### Archivos a modificar

- `pubspec.yaml` — agregar `flutter_local_notifications`
- `lib/main.dart` — descomentar Firebase init, añadir `navigatorKey`, inicializar antes de `runApp`
- `lib/services/firebase_notifications.dart` — reemplazar con la implementación real o eliminar si se crea `notification_service.dart`
- `lib/pages/dashboard.dart` — eliminar `handleBackgroundMessage` top-level huérfano, descomentar y corregir llamada a `handleNotification()` / `NotificationService.initialize()`
- `android/app/src/main/AndroidManifest.xml` — metadato del canal de notificaciones por defecto
- `ios/Runner/AppDelegate.swift` — añadir `UNUserNotificationCenterDelegate` para iOS

### Pasos ordenados

1. **Configurar FlutterFire CLI** (ver sección Tareas de Configuración) → genera `lib/firebase_options.dart`
2. **Agregar `flutter_local_notifications`** a `pubspec.yaml` y ejecutar `flutter pub get`
3. **Crear `lib/services/notification_service.dart`** con:
   - Función top-level `firebaseBackgroundHandler` anotada con `@pragma('vm:entry-point')`
   - Clase `NotificationService` con métodos estáticos:
     - `initialize(BuildContext context)` — punto de entrada desde dashboard
     - `_requestPermissions()` — solicita permisos en iOS y Android 13+
     - `_setupLocalNotifications()` — inicializa canal Android + plugin local
     - `_setupForegroundHandler()` — suscribe a `FirebaseMessaging.onMessage`
     - `_setupBackgroundOpenedHandler()` — suscribe a `FirebaseMessaging.onMessageOpenedApp`
     - `_handleInitialMessage()` — llama a `FirebaseMessaging.instance.getInitialMessage()`
     - `_registerToken(BuildContext context)` — obtiene token y hace PATCH al backend
     - `_onTokenRefresh()` — escucha `FirebaseMessaging.instance.onTokenRefresh`
4. **Actualizar `lib/main.dart`**:
   - Agregar `GlobalKey<NavigatorState> navigatorKey`
   - Llamar `await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` antes de `runApp`
   - Registrar `FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler)` antes de `runApp`
   - Pasar `navigatorKey` al `MaterialApp`
5. **Actualizar `lib/pages/dashboard.dart`**:
   - Eliminar la función top-level `handleBackgroundMessage` (queda en `notification_service.dart`)
   - En `initState` → `addPostFrameCallback`: llamar `NotificationService.initialize(context)` tras `handleModules()`
6. **Actualizar `android/app/src/main/AndroidManifest.xml`**:
   - Añadir metadato `com.google.firebase.messaging.default_notification_channel_id`
7. **Actualizar `ios/Runner/AppDelegate.swift`**:
   - Añadir `UNUserNotificationCenterDelegate` para foreground en iOS
8. **Colocar `GoogleService-Info.plist`** en `ios/Runner/` (ver Tareas de Configuración)
9. **Probar los tres escenarios** en dispositivo físico (el simulador no recibe push reales)

---

## Tareas de Configuración (manuales — fuera del código)

Estas tareas deben realizarse en consolas externas antes o durante la implementación del código:

### Firebase Console / FlutterFire CLI

- [ ] **T1** Instalar FlutterFire CLI: `dart pub global activate flutterfire_cli`
- [ ] **T2** Ejecutar `flutterfire configure` en la raíz del proyecto → genera `lib/firebase_options.dart` y actualiza `google-services.json` e `GoogleService-Info.plist`
- [ ] **T3** Verificar en Firebase Console → Project Settings que la app Android (`com.get.assets`) y la app iOS están registradas

### iOS — Apple Developer Console

- [ ] **T4** En [developer.apple.com](https://developer.apple.com) → Certificates → Keys: crear una APNs Authentication Key (.p8) si no existe
- [ ] **T5** Descargar el archivo `.p8` y anotar el Key ID y Team ID
- [ ] **T6** En Firebase Console → Project Settings → Cloud Messaging → Apple app configuration: subir el archivo `.p8` con su Key ID y Team ID

### iOS — Xcode

- [ ] **T7** Abrir `ios/Runner.xcworkspace` en Xcode
- [ ] **T8** Target Runner → Signing & Capabilities → **+ Capability** → agregar **Push Notifications**
- [ ] **T9** Target Runner → Signing & Capabilities → **+ Capability** → agregar **Background Modes** → marcar **Remote notifications**
- [ ] **T10** Verificar que `GoogleService-Info.plist` esté en el target Runner (se agrega automáticamente con `flutterfire configure` o manualmente desde Firebase Console)

### Android

- [ ] **T11** Verificar en Firebase Console que `google-services.json` corresponde al `applicationId` correcto: `com.get.assets` (el archivo actual puede corresponder al ID original `com.example.flutter_application_1` — revisar)

### Backend

- [ ] **T12** Verificar con el equipo backend que el endpoint `PATCH api/v1/auths2/users/token` acepta el token FCM y lo asocia al usuario autenticado
- [ ] **T13** Confirmar el esquema del payload de las notificaciones (`data.route`, `data.type`, etc.) para implementar la navegación correcta

---

## Criterios de Aceptación

- [ ] La app recibe y muestra notificaciones con la app en primer plano (foreground) como banner visible
- [ ] La app recibe notificaciones con la app en background y las muestra en la bandeja del sistema
- [ ] Al tocar una notificación desde background, la app navega a la sección correcta
- [ ] Con la app cerrada (terminated), al tocar la notificación la app se lanza y navega a la sección correcta
- [ ] El token FCM se registra en el backend del tenant activo al iniciar sesión
- [ ] Si el token se refresca, el nuevo token se registra automáticamente en el backend
- [ ] El comportamiento es correcto en Android (minSdk 24+) e iOS
- [ ] No hay errores en `flutter analyze`

---

## Notas

**`flutter_local_notifications` para foreground:** FCM en Android/iOS no muestra automáticamente una notificación visual cuando la app está en primer plano — solo dispara el stream `onMessage`. Por eso se necesita `flutter_local_notifications` para renderizar el banner manualmente en ese estado.

**Isolate de background:** El handler de background corre en un isolate de Dart separado sin acceso a Provider, GetIt, ni ningún estado de la app. Debe ser autocontenido: solo puede inicializar Firebase, leer SharedPreferences directamente o guardar en Drift.

**`google-services.json` vs `applicationId`:** El `applicationId` del proyecto es `com.get.assets` pero el `namespace` en Gradle es `com.example.flutter_application_1`. Confirmar que `google-services.json` fue generado para `com.get.assets` (campo `package_name`), ya que FCM usa el `applicationId` para identificar el dispositivo.

**Dispositivo físico obligatorio:** Las notificaciones push no funcionan en emuladores de Android ni en simuladores de iOS. Todas las pruebas deben realizarse en dispositivos físicos con conexión a internet.
