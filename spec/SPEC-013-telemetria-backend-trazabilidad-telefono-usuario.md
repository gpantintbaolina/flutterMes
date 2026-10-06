---
id: SPEC-013
title: Telemetría de la app — backend para la trazabilidad teléfono + usuario
created_at: 2026-10-06T00:00:00
status: pending-backend
---

# SPEC-013: Telemetría de la app — backend para la trazabilidad teléfono + usuario

> **Estado:** la parte de la app está hecha (sin commitear, ver § 8). **El backend no existe**:
> no hay ruta, controlador ni tablas en `base`, en ninguna rama. Mientras tanto la app acumula los
> eventos en el teléfono y reintenta el envío.

## Descripción

La app Flutter registra **qué teléfono usa cada operario y qué hace en él**:

- Cada teléfono tiene una identidad estable (`device_id`, `installation_id`, marca, modelo…).
- Cada login abre una **sesión** (`session_id`) que une teléfono y usuario hasta el logout o la
  expiración del token. Un mismo teléfono puede ser usado por varios operarios.
- Se registran eventos de uso: inicio/fin de sesión, tiempo en cada pantalla y paso a
  primer/segundo plano.
- **Todas** las peticiones HTTP de la app llevan cabeceras con el teléfono y la sesión.

Esta spec describe lo que tiene que hacer el backend para recibir y guardar esa información.

## Contexto y Motivación

Hoy no se puede saber desde qué teléfono se hizo una operación ni qué operario lo tenía en ese
momento (por ejemplo, quién distribuyó una línea de recepción o quién confirmó un picking). Con
varios operarios compartiendo terminales, el usuario del token no basta.

La app ya envía los datos; sin el backend:

- Los envíos a `POST api/v1/telemetry/events` fallan. El `Content-Type: *` que se veía en los
  logs de Dio era la respuesta de producción a una ruta inexistente.
- Los eventos se quedan en el teléfono (tabla Drift `TelemetryEvents`) hasta **30 días o 5.000
  eventos**; a partir de ahí se descartan los más antiguos. **Lo que se pierda por esos límites no
  se recupera.**
- Las cabeceras `X-Device-Id` / `X-Session-Id` llegan en cada petición, pero nadie las guarda.

## Análisis Técnico

### 1. Qué hace la app (ya implementado)

| Pieza | Archivo |
| --- | --- |
| Servicio (cola, sesiones, envío) | `lib/services/telemetry/telemetry_service.dart` |
| Identidad del teléfono | `lib/services/telemetry/device_identity.dart` |
| Pantalla visible | `lib/services/telemetry/telemetry_navigator_observer.dart` |
| Cola local (Drift, `schemaVersion` 2) | `lib/database/app_database.dart` → `TelemetryEvents` |
| Cabeceras en cada petición | `lib/services/httpClient.dart` (interceptor `onRequest`) |
| Apertura de sesión tras login | `lib/pages/login_page.dart` |
| Cierre de sesión (logout / 401) | `lib/provider/shared_preferences.dart`, `lib/services/httpClient.dart` |

Cuándo envía: al arrancar, cada 2 minutos, al recuperar la red, al pasar a primer o segundo plano,
al abrir o cerrar sesión y cuando hay 20 eventos pendientes o más. Envía lotes de **hasta 200
eventos**, solo los del tenant actual y con el token actual.

### 2. Endpoint `POST api/v1/telemetry/events`

- **URL:** `https://{tenant}.tenant.{domain}api/v1/telemetry/events` (tenant por dominio, como el
  resto: `InitializeTenancyByDomain`).
- **Auth:** `auth:api`, mismo token Bearer que el resto de la API.
- **Body:** JSON (`Content-Type: application/json`), no `FormData`.
- **Cabeceras:** las de § 4 también llegan en esta petición.

```json
{
  "device": {
    "device_id": "c78d7d03fa9f84fe",
    "installation_id": "81895901-0f32-48f9-b325-df81312a63c4",
    "platform": "android",
    "brand": "samsung",
    "model": "SM-A256B",
    "os_version": "14",
    "app_version": "1.0.11+244"
  },
  "events": [
    {
      "type": "session_start",
      "session_id": "73386217-4f97-4698-b9e6-acfeac66d4ed",
      "user_id": 9,
      "occurred_at": "2026-10-06T08:00:00.000Z",
      "data": { "reason": "login", "device": { "...": "igual que arriba" } }
    },
    {
      "type": "screen_view",
      "session_id": "73386217-4f97-4698-b9e6-acfeac66d4ed",
      "user_id": 9,
      "occurred_at": "2026-10-06T08:03:10.000Z",
      "data": {
        "screen": "/sgaReceptionDistributionList",
        "started_at": "2026-10-06T08:01:00.000Z",
        "ended_at": "2026-10-06T08:03:10.000Z",
        "duration_ms": 130000
      }
    }
  ]
}
```

#### 2.1 Tipos de evento

| `type` | `data` | Cuándo |
| --- | --- | --- |
| `session_start` | `reason`: `login` \| `resume`; `device` | Tras el login. `resume`: usuario ya logueado al instalar la versión con telemetría. |
| `session_end` | `reason`: `logout` \| `expired` \| `replaced` \| `orphan` | Logout, 401, nuevo login sin cerrar el anterior, o sesión sin token al arrancar. |
| `screen_view` | `screen`, `started_at`, `ended_at`, `duration_ms` | Al salir de una pantalla o pasar a segundo plano. |
| `app_start` | `{}` | Arranque de la app con sesión abierta. |
| `app_foreground` | `screen` (puede ser `null`) | La app vuelve a primer plano. |
| `app_background` | `screen` (puede ser `null`) | La app pasa a segundo plano. |

- `session_id` y `user_id` pueden llegar `null` (eventos sin sesión abierta).
- Todas las fechas van en **UTC, ISO 8601**.
- `screen` es el `RouteSettings.name` de la ruta. Las rutas sin nombre llegan como
  `unnamed:CupertinoPageRoute<dynamic>` o similar (§ 8).
- El backend debe **aceptar y guardar tipos desconocidos** (guardar `type` + `data` crudo), para
  que la app pueda añadir eventos sin desplegar el backend a la vez.

#### 2.2 Respuesta

- **2xx** (preferible `200` con `{"success": true, "data": {"received": N}}` y
  `Content-Type: application/json`). Con un 2xx **la app borra el lote del teléfono**.
- Cualquier otra respuesta, o un timeout (15 s): la app guarda el lote y lo reintenta en el
  siguiente envío.
- **Un evento inválido no debe tumbar el lote:** si uno no valida, se descarta (y se registra en
  el log) y se guardan los demás. Si el endpoint devuelve 422 por un solo evento, la app
  reintentará ese lote para siempre hasta descartarlo por antigüedad.
- `401`: la app no hace nada especial en este envío (el interceptor de 401 solo actúa en las
  peticiones de `GetHttpClientCustom`).

#### 2.3 Validación

| Campo | Regla |
| --- | --- |
| `device.device_id` | requerido, string ≤ 191 |
| `device.*` resto | opcionales, string ≤ 191 |
| `events` | requerido, array, 1–200 elementos |
| `events.*.type` | requerido, string ≤ 50 |
| `events.*.session_id` | nullable, uuid |
| `events.*.user_id` | nullable, integer |
| `events.*.occurred_at` | requerido, fecha ISO 8601 |
| `events.*.data` | nullable, objeto |

### 3. Modelo de datos propuesto

Tablas en la base de datos de **cada tenant**.

**`telemetry_devices`** — un registro por teléfono.

| Columna | Tipo | Notas |
| --- | --- | --- |
| id | bigint PK | |
| device_id | string unique | Identificador estable del teléfono |
| installation_id | string | Cambia si se reinstala la app |
| platform, brand, model, os_version, app_version | string nullable | Se actualizan con cada lote |
| first_seen_at, last_seen_at | timestamp | |
| last_user_id | bigint nullable | Último usuario con sesión en el teléfono |

**`telemetry_sessions`** — un registro por login en un teléfono.

| Columna | Tipo | Notas |
| --- | --- | --- |
| id | bigint PK | |
| session_id | uuid unique | El de la app |
| device_id | FK → telemetry_devices | |
| user_id | bigint | **El del evento**, no el del token (§ 5.1) |
| started_at | timestamp nullable | De `session_start` |
| ended_at | timestamp nullable | De `session_end` |
| start_reason, end_reason | string nullable | |
| app_version | string nullable | |

**`telemetry_events`** — eventos crudos.

| Columna | Tipo | Notas |
| --- | --- | --- |
| id | bigint PK | |
| event_id | uuid unique nullable | Deduplicación (§ 5.2) |
| device_id | FK | |
| session_id | uuid nullable, índice | |
| user_id | bigint nullable, índice | Del evento |
| auth_user_id | bigint | Usuario del token que envió el lote |
| type | string, índice | |
| occurred_at | timestamp, índice | |
| data | json | |
| received_at | timestamp | |

Al procesar un lote:

1. Hacer upsert del dispositivo por `device_id`.
2. Insertar los eventos.
3. Con cada `session_start` / `session_end`, crear o actualizar `telemetry_sessions`. Una sesión
   puede recibir el `session_end` antes que el `session_start` si llegan en lotes distintos: hacer
   upsert por `session_id` en los dos casos.

### 4. Registro de peticiones por cabeceras (opcional, recomendado)

Todas las peticiones de la app llevan:

| Cabecera | Contenido |
| --- | --- |
| `X-Device-Id` | `device_id` |
| `X-Installation-Id` | `installation_id` |
| `X-App-Version` | p. ej. `1.0.11+244` |
| `X-Platform` | `android` / `ios` |
| `X-Session-Id` | `session_id` (no va si no hay sesión, p. ej. en el login) |

Un middleware sobre las rutas `auth:api` que guarde método, ruta, código de respuesta, usuario
del token y estas cabeceras permite responder "qué teléfono y qué sesión hizo esta operación".

- Para no cargar todas las peticiones, se puede limitar a métodos de escritura
  (`POST/PUT/PATCH/DELETE`) o encolarlo.
- La web no envía estas cabeceras: el middleware no debe exigirlas.
- Alternativa más ligera: guardar solo `X-Session-Id` en las tablas de movimientos que ya existen
  (`sga_article_movements`, etc.).

### 5. Casos a tener en cuenta

#### 5.1 El `user_id` del evento puede no ser el usuario del token

La app agrupa la cola por tenant, no por usuario. Si el operario A cierra sesión sin red y luego
entra B en el mismo teléfono, los eventos pendientes de A (incluido su `session_end`) se envían
con el token de B.

- **No rechazar** eventos cuyo `user_id` sea distinto del usuario autenticado.
- Guardar las dos cosas: `user_id` (del evento) y `auth_user_id` (del token).
- Opcional: comprobar que `user_id` existe en el tenant; si no, guardarlo igualmente marcado.

#### 5.2 Duplicados

Si el backend guarda un lote pero la respuesta no llega al teléfono (timeout, corte de red), la
app reenvía el mismo lote. **Hoy los eventos no llevan identificador único**, así que el backend
no puede deduplicar.

Propuesta (requiere cambio en la app, § 8): la app añade `event_id` (uuid v4) a cada evento y
el backend ignora los `event_id` ya existentes (`insertOrIgnore` / unique). Mientras la app no lo
envíe, `event_id` llega `null` y se acepta tal cual.

#### 5.3 Eventos con fechas antiguas

Pueden llegar eventos de hasta 30 días atrás (cola offline). No validar `occurred_at` contra la
hora actual más allá de rechazar fechas futuras absurdas (p. ej. > 1 día de margen, por relojes
desajustados).

#### 5.4 Volumen y retención

Estimación: unas decenas de eventos por operario y turno (`screen_view` es el más frecuente).
Definir una retención (p. ej. 12 meses) con un job que purgue `telemetry_events`; las sesiones y
los dispositivos se pueden conservar más tiempo.

### 6. Consulta en la web (fase 2)

Fuera del alcance mínimo, pero sin esto los datos solo se ven en BD. Propuesta:

- **Dispositivos:** listado con último usuario, última conexión y versión de la app.
- **Sesiones:** filtro por usuario, dispositivo y fechas; duración de cada sesión.
- **Detalle de sesión:** línea de tiempo de pantallas y tiempo en cada una.

Endpoints de lectura (`GET api/v1/telemetry/devices`, `.../sessions`,
`.../sessions/{session_id}/events`) con permisos de administración.

### 7. Ubicación en el backend

Hay un módulo `Tracking`, pero es de lotes y etiquetas, **no tiene relación con esto**. Opciones:

- Dentro de `Auths2`, junto a usuarios (el `menu-config` de usuario vive hoy en `SGA` por motivos
  históricos, no tomarlo como referencia).
- Un módulo nuevo `Telemetry`.

Decisión del equipo de back.

### 8. Pendiente en la app

| Tarea | Detalle |
| --- | --- |
| Commit | Todo lo de § 1 está **sin commitear** y mezclado con otros cambios en local. Hacer un commit solo con la telemetría (incluye la migración Drift a `schemaVersion` 2 y `app_database.g.dart` regenerado). |
| `event_id` | Añadir una columna uuid en `TelemetryEvents` (migración a `schemaVersion` 3), rellenarla en `_enqueue` y enviarla en `flush`. Hacerlo **antes** de que el endpoint esté en producción. |
| Rutas sin nombre | 1 de las 48 rutas de `lib/config/routes.dart` no tiene `RouteSettings(name:)`, y tampoco las pantallas abiertas con `Navigator.push` fuera de `RoutesV2`. Llegan como `unnamed:…`. |
| Ya corregido | El cliente Dio de telemetría usa `ResponseType.bytes`: ya no aparece el aviso `Failed to parse the media type: *`. |

## Criterios de Aceptación

- [ ] `POST api/v1/telemetry/events` existe en todos los tenants, con `auth:api`, y responde 2xx
      con un lote válido.
- [ ] Se crean o actualizan `telemetry_devices`, `telemetry_sessions` y `telemetry_events` según § 3.
- [ ] Un lote con un evento inválido guarda los válidos y devuelve 2xx.
- [ ] Se aceptan eventos con `user_id` distinto del usuario del token, guardando ambos.
- [ ] Se aceptan tipos de evento desconocidos.
- [ ] Reenviar el mismo lote con `event_id` no duplica eventos.
- [ ] La respuesta lleva `Content-Type: application/json`.
- [ ] (Opcional) El middleware de § 4 guarda dispositivo y sesión de las peticiones de escritura.
- [ ] Hay un job de retención configurado.

## Cómo probarlo

1. Con un usuario de preprod, llamar al endpoint con el body de ejemplo de § 2 y comprobar las
   tres tablas.
2. Instalar la app apuntando a preprod (`lib/config/domain.dart`), iniciar sesión, navegar por
   2–3 pantallas, pasar la app a segundo plano y cerrar sesión. Comprobar que llegan
   `session_start`, `screen_view`, `app_background` y `session_end` con el mismo `session_id`.
3. Modo avión: navegar, cerrar sesión, entrar con otro usuario y volver a tener red. Comprobar
   que llegan los eventos del primer usuario con su `user_id` y `auth_user_id` del segundo (§ 5.1).
4. Reenviar el mismo lote dos veces y comprobar que no se duplica (§ 5.2, cuando la app envíe
   `event_id`).
