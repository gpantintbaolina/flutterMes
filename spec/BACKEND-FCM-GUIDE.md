# Guía de integración — Firebase Push Notifications (Backend)

**Proyecto Firebase:** `mes-tobalina`  
**App Android:** `com.get.assets`  
**Versión FCM API:** v1 (HTTP)

---

## 1. Cómo funciona el flujo completo

```
[Backend] → FCM HTTP v1 API → Firebase → Dispositivo del usuario
                                              ↓
                                   App recibe la notificación
                                   (foreground / background / terminated)
                                              ↓
                                   App navega a la sección indicada
                                   en el campo data.module
```

El dispositivo se identifica ante FCM mediante un **token** único. La app envía ese token al backend cada vez que el usuario inicia sesión o cuando FCM lo renueva.

---

## 2. Recepción del token del dispositivo

La app hace la siguiente llamada al iniciar sesión en el dashboard:

```
POST /api/v1/auths2/users/token
Authorization: Bearer <jwt_del_usuario>
Content-Type: application/json

{
  "token": "eY3k9...FCM_TOKEN_COMPLETO...xQp"
}
```

**El backend debe:**

- Almacenar el token asociado al usuario autenticado (campo `fcm_token` en la tabla de usuarios o una tabla `device_tokens`)
- Reemplazar el token anterior del mismo usuario si ya existía
- Un mismo usuario puede tener varios tokens (un dispositivo por token) — decidir si se permite multi-dispositivo o se reemplaza siempre

---

## 3. Autenticación con FCM HTTP v1

La API v1 requiere un **access token OAuth 2.0** generado desde una cuenta de servicio de Firebase.

### 3.1 Obtener la cuenta de servicio

1. Ir a [Firebase Console](https://console.firebase.google.com) → Proyecto `mes-tobalina`
2. Engranaje → **Configuración del proyecto** → pestaña **Cuentas de servicio**
3. Clic en **Generar nueva clave privada** → descarga un JSON

El JSON tiene esta estructura:

```json
{
  "type": "service_account",
  "project_id": "mes-tobalina",
  "private_key_id": "...",
  "private_key": "-----BEGIN RSA PRIVATE KEY-----\n...",
  "client_email": "firebase-adminsdk-xxxx@mes-tobalina.iam.gserviceaccount.com",
  "client_id": "...",
  "auth_uri": "https://accounts.google.com/o/oauth2/auth",
  "token_uri": "https://oauth2.googleapis.com/token"
}
```

> **Seguridad:** guardar este JSON como secreto de entorno (`FIREBASE_SERVICE_ACCOUNT`). Nunca committed en el repo.

### 3.2 Generar el access token (cada ~60 min)

El access token expira en 3600 segundos. Cachear y renovar antes de que expire.

**Node.js (google-auth-library):**

```js
const { GoogleAuth } = require("google-auth-library");

const auth = new GoogleAuth({
  credentials: JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT),
  scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
});

async function getAccessToken() {
  const client = await auth.getClient();
  const token = await client.getAccessToken();
  return token.token;
}
```

**Python (google-auth):**

```python
import json, os
from google.oauth2 import service_account
import google.auth.transport.requests

def get_access_token():
    credentials = service_account.Credentials.from_service_account_info(
        json.loads(os.environ['FIREBASE_SERVICE_ACCOUNT']),
        scopes=['https://www.googleapis.com/auth/firebase.messaging']
    )
    request = google.auth.transport.requests.Request()
    credentials.refresh(request)
    return credentials.token
```

---

## 4. Enviar una notificación

### Endpoint

```
POST https://fcm.googleapis.com/v1/projects/mes-tobalina/messages:send
Authorization: Bearer <access_token>
Content-Type: application/json
```

### Estructura del payload

```json
{
  "message": {
    "token": "<fcm_token_del_dispositivo>",

    "notification": {
      "title": "Nueva orden de trabajo",
      "body": "Se te ha asignado la OT #4521 — Revisión bomba sector 3"
    },

    "data": {
      "module": "gmao_view_technical",
      "id": "4521",
      "type": "work_order"
    },

    "android": {
      "priority": "high",
      "notification": {
        "channel_id": "high_importance_channel",
        "priority": "max",
        "default_sound": "true",
        "default_vibrate_timings": "true"
      }
    }
  }
}
```

> **Importante:** el `channel_id` debe ser exactamente `high_importance_channel`. Es el canal configurado en la app. Si no se especifica, la notificación puede no mostrarse en Android 8+.

---

## 5. Contrato de navegación — campo `data`

Cuando el usuario toca la notificación, la app lee el campo `data` para navegar a la sección correcta.

| Campo    | Tipo   | Obligatorio | Descripción                                |
| -------- | ------ | ----------- | ------------------------------------------ |
| `module` | string | Sí          | Clave del módulo destino (ver tabla abajo) |
| `id`     | string | No          | ID numérico de la entidad (como string)    |
| `type`   | string | No          | Tipo de entidad dentro del módulo          |

### 5.1 Tabla de módulos disponibles

| Valor de `data.module`    | Destino en la app                   | `id` requerido                                  |
| ------------------------- | ----------------------------------- | ----------------------------------------------- |
| `gmao_view_technical`     | Lista de órdenes de trabajo técnico | No (abre lista) / Sí (abre formulario de la OT) |
| `gmao_maintenance_orders` | Lista de órdenes de mantenimiento   | No                                              |
| `gmao_special_orders`     | Órdenes especiales                  | No                                              |
| `gmao_requests`           | Lista de solicitudes GMAO           | No                                              |
| `gmao_requests_admin`     | Lista de solicitudes (vista admin)  | No                                              |
| `gmao_report_merma`       | Reporte de merma                    | No                                              |
| `gmao_assets2`            | Lista de activos                    | No                                              |
| `workers`                 | Lista de trabajadores (CAE)         | No                                              |
| `businesses`              | Lista de empresas (CAE)             | No                                              |
| `access`                  | Control de acceso (CAE)             | No                                              |
| `epis_assignment`         | Asignación de EPIs                  | No                                              |
| `sgav2_receptions`        | Recepciones (SGA)                   | No                                              |
| `sgav2_locations`         | Ubicaciones (SGA)                   | No                                              |
| `sgav2_delivery_notes`    | Albaranes (SGA)                     | No                                              |
| `sgav2_article_transfers` | Transferencias de artículos (SGA)   | No                                              |
| `sgav2_picking_lipasam`   | Picking (SGA)                       | No                                              |
| `sgav2_orders_lipasam`    | Pedidos SAP Lipasam (SGA)           | No                                              |
| `sga_entry_out_articles`  | Entradas/salidas de artículos (SGA) | No                                              |
| `warehouse_stocks`        | Stock de almacén (SGA)              | No                                              |
| `training_approvals`      | Aprobaciones de formación (STAFF)   | No                                              |

### 5.2 Ejemplos por caso de uso

**Nueva OT asignada al técnico (abre directamente el formulario):**

```json
"data": {
  "module": "gmao_view_technical",
  "id": "4521",
  "type": "work_order"
}
```

**Solicitud de GMAO pendiente de aprobación (abre la lista):**

```json
"data": {
  "module": "gmao_requests_admin"
}
```

**Alerta de stock bajo en almacén:**

```json
"data": {
  "module": "warehouse_stocks"
}
```

**Aprobación de formación pendiente:**

```json
"data": {
  "module": "training_approvals"
}
```

---

## 6. Ejemplos de código completos

### Node.js

```js
const { GoogleAuth } = require("google-auth-library");
const axios = require("axios");

const FCM_URL =
  "https://fcm.googleapis.com/v1/projects/mes-tobalina/messages:send";

async function sendPushNotification({ token, title, body, module, id }) {
  const auth = new GoogleAuth({
    credentials: JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT),
    scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
  });
  const client = await auth.getClient();
  const accessToken = (await client.getAccessToken()).token;

  const data = { module };
  if (id) data.id = String(id);

  await axios.post(
    FCM_URL,
    {
      message: {
        token,
        notification: { title, body },
        data,
        android: {
          priority: "high",
          notification: {
            channel_id: "high_importance_channel",
            priority: "max",
            default_sound: "true",
            default_vibrate_timings: "true",
          },
        },
      },
    },
    {
      headers: { Authorization: `Bearer ${accessToken}` },
    },
  );
}

// Uso
await sendPushNotification({
  token: user.fcm_token,
  title: "Nueva orden de trabajo",
  body: `OT #${order.id} — ${order.description}`,
  module: "gmao_view_technical",
  id: order.id,
});
```

### Python

```python
import json, os
import requests
from google.oauth2 import service_account
import google.auth.transport.requests

FCM_URL = 'https://fcm.googleapis.com/v1/projects/mes-tobalina/messages:send'

def get_access_token():
    credentials = service_account.Credentials.from_service_account_info(
        json.loads(os.environ['FIREBASE_SERVICE_ACCOUNT']),
        scopes=['https://www.googleapis.com/auth/firebase.messaging']
    )
    credentials.refresh(google.auth.transport.requests.Request())
    return credentials.token

def send_push_notification(token, title, body, module, entity_id=None):
    data = {'module': module}
    if entity_id:
        data['id'] = str(entity_id)

    payload = {
        'message': {
            'token': token,
            'notification': {'title': title, 'body': body},
            'data': data,
            'android': {
                'priority': 'high',
                'notification': {
                    'channel_id': 'high_importance_channel',
                    'priority': 'max',
                    'default_sound': 'true',
                    'default_vibrate_timings': 'true',
                }
            }
        }
    }

    response = requests.post(
        FCM_URL,
        json=payload,
        headers={'Authorization': f'Bearer {get_access_token()}'}
    )
    response.raise_for_status()
    return response.json()

# Uso
send_push_notification(
    token=user.fcm_token,
    title='Solicitud pendiente',
    body='Tienes una solicitud GMAO esperando aprobación',
    module='gmao_requests_admin'
)
```

### Firebase Admin SDK (Node.js — alternativa simplificada)

Si se prefiere usar el SDK oficial en lugar de la API REST directamente:

```js
const admin = require("firebase-admin");

admin.initializeApp({
  credential: admin.credential.cert(
    JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT),
  ),
});

async function sendNotification({ token, title, body, module, id }) {
  await admin.messaging().send({
    token,
    notification: { title, body },
    data: { module, ...(id ? { id: String(id) } : {}) },
    android: {
      priority: "high",
      notification: {
        channelId: "high_importance_channel",
        priority: "max",
        defaultSound: true,
        defaultVibrateTimings: true,
      },
    },
  });
}
```

---

## 7. Envío masivo (múltiples dispositivos)

Para notificar a todos los dispositivos de un mismo tenant o un grupo de usuarios, iterar sobre los tokens almacenados. FCM no tiene una API de broadcast por tenant — el broadcast debe construirlo el backend.

```js
async function notifyAllUsersOfTenant(tenantId, notification) {
  const tokens = await db.query(
    "SELECT fcm_token FROM users WHERE tenant_id = ? AND fcm_token IS NOT NULL",
    [tenantId],
  );

  // FCM admite hasta 500 tokens por batch con sendEachForMulticast
  const results = await admin.messaging().sendEachForMulticast({
    tokens: tokens.map((u) => u.fcm_token),
    notification,
    data: notification.data,
    android: {
      priority: "high",
      notification: { channelId: "high_importance_channel" },
    },
  });

  // Limpiar tokens inválidos
  results.responses.forEach((res, i) => {
    if (
      !res.success &&
      res.error?.code === "messaging/registration-token-not-registered"
    ) {
      db.query("UPDATE users SET fcm_token = NULL WHERE fcm_token = ?", [
        tokens[i].fcm_token,
      ]);
    }
  });
}
```

---

## 8. Gestión de errores FCM

| Código de error                     | Causa                             | Acción                             |
| ----------------------------------- | --------------------------------- | ---------------------------------- |
| `registration-token-not-registered` | Token expirado o app desinstalada | Eliminar el token de la BD         |
| `invalid-argument`                  | Token mal formado                 | Eliminar el token de la BD         |
| `quota-exceeded`                    | Límite de mensajes por proyecto   | Esperar y reintentar con backoff   |
| `unavailable`                       | FCM temporalmente caído           | Reintentar con backoff exponencial |
| `internal-error`                    | Error en el servidor de FCM       | Reintentar                         |

---

## 9. Probar sin la app (curl)

```bash
# 1. Obtener access token (reemplazar con tu service account)
ACCESS_TOKEN=$(python3 -c "
import json, os
from google.oauth2 import service_account
import google.auth.transport.requests
creds = service_account.Credentials.from_service_account_file(
    'service-account.json',
    scopes=['https://www.googleapis.com/auth/firebase.messaging']
)
creds.refresh(google.auth.transport.requests.Request())
print(creds.token)
")

# 2. Enviar notificación
curl -X POST \
  https://fcm.googleapis.com/v1/projects/mes-tobalina/messages:send \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "message": {
      "token": "<FCM_TOKEN_DEL_DISPOSITIVO>",
      "notification": {
        "title": "Test de notificación",
        "body": "Mensaje de prueba desde curl"
      },
      "data": {
        "module": "gmao_view_technical"
      },
      "android": {
        "priority": "high",
        "notification": {
          "channel_id": "high_importance_channel"
        }
      }
    }
  }'
```

También se puede enviar una notificación de prueba directamente desde **Firebase Console → Messaging → Nueva campaña** seleccionando el token del dispositivo.

---

## 10. Dependencias a instalar

| Plataforma | Paquete                                            |
| ---------- | -------------------------------------------------- |
| Node.js    | `firebase-admin` o `google-auth-library` + `axios` |
| Python     | `firebase-admin` o `google-auth` + `requests`      |
| PHP        | `kreait/firebase-php`                              |
| Laravel    | `kreait/laravel-firebase`                          |
| Ruby       | `googleauth` gem                                   |
