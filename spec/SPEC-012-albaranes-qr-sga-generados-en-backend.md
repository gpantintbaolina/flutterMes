---
id: SPEC-012
title: Albaranes con QR de Cross Docking y Picking generados en el backend — contrato de endpoints
created_at: 2026-09-16T00:00:00
status: backend-implemented
---

# SPEC-012: Albaranes con QR de Cross Docking y Picking generados en el backend

> **Estado:** backend implementado y desplegado en preprod (`develop2` @ `7ca227a921`, commit
> `736cbe53fb`). Contrato verificado contra datos reales de lipasam el 16/09/2026 (§ 9).
> **Pendiente: la migración en la app** (§ 10) y tres validaciones de campo (§ 11).

## Descripción

Contrato de los endpoints que la app Flutter usará para dejar de maquetar en local los albaranes
con QR que todavía se generan en el cliente:

- **Albarán de Cross Docking** (`lib/pages/sga_location_unified_form.dart:1128`, `_printQr()`).
- **Albarán de Traslado / Picking** (`lib/pages/sga_picking.dart:451`, `_printQr()`).
- **Reimpresión del albarán de Cross Docking** (`lib/pages/sga_etiquet_list.dart:168`).

Es la continuación de **SPEC-070** (etiqueta QR de 101 × 76 mm de recepción/distribución), ya
migrado en la app: `lib/components/sga_qr_label_printer.dart` pide el HTML a
`GET /sga/labels/qr/print` y lo imprime con `Printing.convertHtml`.

Requisito que motivó el documento: **el tamaño de página se cambia desde el backend sin
recompilar la app** (§ 4). Implementado.

## Contexto y Motivación

Tras SPEC-070 quedaban cuatro sitios en la app componiendo el documento con `pw.*` del paquete
`pdf` y generando el QR con `qr_flutter`:

| Pantalla | Qué imprime | Papel hardcodeado | Tipo que le corresponde |
| --- | --- | --- | --- |
| `sga_location_unified_form.dart:1128` | Albarán de Cross Docking | A5 | `crossdocking_order` |
| `sga_picking.dart:451` | Albarán de Traslado / Picking | A5 | `internal_order` |
| `sga_etiquet_list.dart:168` | Reimpresión del QR de un grupo de traslado | A4 | `crossdocking_group` |
| `sga_list_qr_report.dart:66` | QR suelto de 10 × 10 cm | A4 | — (fuera de alcance) |

`sga_etiquet_list` no era un "QR suelto": lee grupos de
`GET api/v1/sga/articles/transfers/qrJson` y **reimprime el QR de un cross docking ya creado**.
Por eso se registró `crossdocking_group`, que comparte plantilla con `crossdocking_order` — la
primera impresión y la reimpresión tienen que salir idénticas, que es justo lo que se rompió con
la etiqueta de 101 × 76 cuando cada cliente la maquetaba por su cuenta.

`sga_list_qr_report.dart` sí queda fuera: es un QR pelado centrado en la hoja, sin datos
alrededor. Lo que procede ahí es eliminar la duplicación en la app, no un endpoint.

## Análisis Técnico

### 1. Qué imprimía la app (replicado en las plantillas del backend)

#### 1.1 Cross Docking

| Bloque | Rótulo | Contenido |
| --- | --- | --- |
| Cabecera | `CROSS DOCKING` / `ALBARÁN DE ENTREGA` | fija |
| QR | pie `Escanear para validar` | `group_uuid` |
| ID de transferencia | `ID DE TRANSFERENCIA` | el mismo `group_uuid`, en texto |
| Fecha | `FECHA DE EMISIÓN` | `dd/mm/yyyy  HH:MM` |
| Almacén destino | `ALMACÉN DESTINO` | `warehouse.code` + `warehouse.location` |
| Contacto | `CONTACTO` | `warehouse.phone`, `warehouse.email` |
| Artículos | `ARTÍCULOS A TRASLADAR` | tabla `sku_code` / `short_desc` / uds. |
| Observaciones | `OBSERVACIONES` | texto libre del formulario |
| Pie | `Documento generado el …` / `GetAssets-e · SGA` | fija |

La **matrícula del vehículo** (`vehicle_plate`) se pedía en el formulario y **no se imprimía**.
La plantilla del backend sí la incluye — verificado en § 9.

#### 1.2 Picking / Traslado

| Bloque | Rótulo | Contenido |
| --- | --- | --- |
| Cabecera | `TRASLADO` / `PICKING SGA` | fija |
| QR | pie `Escanear para validar` | ver § 3 |
| Orden | `ORDEN` | `order.code` |
| Fecha | `FECHA` | `dd/mm/yyyy  HH:MM` |
| Origen | `ORIGEN` | `warehouse_from.name` |
| Destino | `DESTINO` | `warehouse_to.name` |
| Artículos | `ARTÍCULOS` | `lines[]` con `status != 'cancelled'`: `article.sku_code` / `article.short_desc` / `requested_quantity` |
| Pie | `Generado el …` / `GetAssets-e · SGA` | fija |

### 2. Por qué no bastaba con añadir un `type` a SPEC-070

El contrato original era `?type=…&id=<registro>` resolviendo **una línea** con campos fijos.
Estos albaranes rompían ese molde por tres motivos, y los tres están resueltos en el diseño final:

1. **Son documentos de cabecera + N líneas** → plantilla propia (`buildDeliveryNoteHtml`).
2. **Cross Docking se imprime antes de que exista el registro** → `source: payload` y endpoint
   `POST /render`.
3. **El tamaño no es el de la etiqueta** → `page` declarado por tipo (§ 4).

### 3. El QR de Picking: defecto corregido

En `sga_picking.dart:244` el contenido del QR se genera así:

```dart
_qrData = DateTime.now().toIso8601String();
```

y **nunca se envía al backend**. El QR que se imprime hoy en el albarán de picking codifica un
timestamp que el servidor no ha visto nunca, así que escanearlo no resuelve contra nada.

El backend lo resuelve ahora como `order.code` (con `order.id` de reserva). **Es un cambio de
comportamiento**, no una migración transparente: queda pendiente de validar con almacén (§ 11).

### 4. Tamaño de página controlado desde el backend

Cada tipo declara su `page` en `SgaQrLabelService::TYPES`, y ese dato viaja al cliente por dos
vías, para que la app no lleve ni un tamaño hardcodeado:

- En el **JSON** de `POST /sga/labels/qr` y `POST /sga/labels/qr/render`, bajo `data.page`
  (`SgaQrLabelController.php:103`).
- En las **cabeceras** de `GET /sga/labels/qr/print` (`SgaQrLabelController.php:85-86`):

```
X-Label-Width-Mm: 148
X-Label-Height-Mm: 210
```

Las dos vías son necesarias: cross docking es `source: payload`, no puede usar `/print`, y por
tanto nunca vería las cabeceras.

Cambiar el albarán de A5 a A4, o la etiqueta a otra medida, pasa a ser un cambio de una constante
en `SgaQrLabelService`.

### 5. Endpoints

Base URL `https://<tenant>.<host>/api/v1/sga/labels/qr`, middleware `auth:api` (Bearer token de
plataforma) y tenancy por dominio. Definidos en `src/Modules/SGA/Routes/api.php:229-234`.

| Método | Ruta | Para qué |
| --- | --- | --- |
| `GET` | `/types` | Tipos con metadatos: `type`, `label`, `page` (mm), `source`, `max_copies` |
| `POST` | `/` | HTML en JSON. Solo tipos `source: record` (es el que usa el backoffice web) |
| `POST` | `/render` | Igual, pero acepta **además** los tipos `source: payload`. Devuelve `group_uuid` |
| `GET` | `/print` | HTML directo (`text/html`) con cabeceras `X-Label-*-Mm`. Solo tipos `record` |

> `POST /render` acepta también los tipos `record`, así que la app puede usarlo como camino único
> si le conviene; `/print` queda como atajo para los `record`.

#### 5.1 `GET /types`

```json
{
  "success": true,
  "data": [
    {
      "type": "reception_line",
      "label": "Etiqueta de recepción",
      "page": { "width_mm": 101, "height_mm": 76, "orientation": "landscape" },
      "source": "record",
      "max_copies": 100
    }
  ]
}
```

| Campo | Para qué lo usa la app |
| --- | --- |
| `page.width_mm` / `page.height_mm` | construir el `PdfPageFormat` con el que se renderiza y que se sugiere en el diálogo |
| `page.orientation` | informativo; las medidas ya vienen resueltas |
| `source` | `record` → se pide con `id`; `payload` → se pide con cuerpo |
| `max_copies` | acotar el selector de copias, hoy sin tope en la app |

> **Ruptura de compatibilidad:** antes devolvía `["reception_line","distribution_line"]`. Ahora
> devuelve objetos. La app no lo consumía todavía; el backoffice web debe confirmarse.

#### 5.2 Tipos con `source: "record"`

```
GET /api/v1/sga/labels/qr/print?type=internal_order&id=<order_id>&copies=1&auto_print=0
GET /api/v1/sga/labels/qr/print?type=crossdocking_group&id=<group_uuid>&copies=1&auto_print=0
```

#### 5.3 Tipos con `source: "payload"` — Cross Docking

```
POST /api/v1/sga/labels/qr/render
Authorization: Bearer <token_plataforma>
Content-Type: application/json

{
  "type": "crossdocking_order",
  "copies": 1,
  "auto_print": false,
  "payload": {
    "id_warehouse_from": 3,
    "id_warehouse_to": 7,
    "vehicle_plate": "1234ABC",
    "datetime": "2026-09-16 14:30",
    "observations": "Entregar en muelle 2",
    "articles": [ { "stock_id": 9912, "quantity": 4 } ]
  }
}
```

Respuesta `200`:

```json
{
  "success": true,
  "data": {
    "html": "<!DOCTYPE html>…",
    "group_uuid": "60e43c44-6d26-49c6-a36d-1ce1d6d9ca8a",
    "qr_content": "60e43c44-6d26-49c6-a36d-1ce1d6d9ca8a",
    "copies": 1,
    "page": { "width_mm": 148, "height_mm": 210, "orientation": "portrait" },
    "fields": { "…": "…" }
  }
}
```

- El backend **genera el `group_uuid`** (`Str::uuid()`) y lo devuelve. La app lo guarda y lo manda
  tal cual a `articles/transfers/create/crossdocking/slot`, como hace hoy con el suyo. El
  identificador deja de depender del reloj del dispositivo.
- El backend **resuelve almacén destino y artículos** desde los ids (`id_warehouse_to`,
  `stock_id`). La app deja de componerlos (`SgaLocationUnifiedLogic.buildPrintArticles`).
- `render` **no crea nada**: solo reserva el uuid. Verificado en § 9.

### 6. Tipos registrados

| `type` | Origen (`id`) | `source` | `page` | `page_break` | `max_copies` |
| --- | --- | --- | --- | --- | --- |
| `reception_line` | `sga_albaran_reception_lines.id` | record | 101 × 76 | `flow` | 100 |
| `distribution_line` | `sga_albaran_reception_lines.id` | record | 101 × 76 | `flow` | 100 |
| `internal_order` | `sga_internal_orders.id` | record | 148 × 210 | `page` | 10 |
| `crossdocking_group` | `sga_article_transfers.group_uuid` | record | 148 × 210 | `page` | 10 |
| `crossdocking_order` | — (payload) | payload | 148 × 210 | `page` | 10 |

`page_break: flow` = varias etiquetas por hoja; `page` = una por página. Con `copies=3` la
etiqueta mete 1 salto y el albarán mete uno por copia.

### 7. Parámetros

| Parámetro | Req. | Tipo | Notas |
| --- | --- | --- | --- |
| `type` | sí | string | Uno de § 6. Otro valor → `422` |
| `id` | sí (`record`) | int/string | Id del registro. `crossdocking_group` usa el `group_uuid` |
| `payload` | sí (`payload`) | object | Datos para componer el documento |
| `copies` | no | int | 1–`max_copies` del tipo. Por defecto `1`. El documento ya viene repetido |
| `auto_print` | no | bool | Por defecto `true`. **La app envía siempre `0`** |

### 8. Errores

**Siempre JSON, nunca HTML**, también en `/print`.

| Código | Cuerpo | Cuándo |
| --- | --- | --- |
| `422` | `{ "success": false, "errors": { "type": ["…"] } }` | `type` no soportado, falta `id`/`payload`, `copies` fuera de rango |
| `422` | `{ "success": false, "message": "No se encontró la línea de recepción #999999." }` | El registro no existe |
| `401` | estándar de la plataforma | Token ausente o caducado |

La app ya cubre las dos formas en `_qrLabelErrorMessage`
(`lib/components/sga_qr_label_printer.dart`).

### 9. Verificación en preprod (16/09/2026)

Ejecutada contra el tenant `lipasam` en `develop2 @ 7ca227a921`, invocando
`SgaQrLabelService::render()` directamente (no se pudo montar un token de Passport: el modelo de
usuario no es `App\Models\User`). El envoltorio HTTP se verificó leyendo el controlador.

**Contenido del QR — comparado contra la fórmula que usaba la app:**

| Tipo | Resultado |
| --- | --- |
| `reception_line` | **Idéntico en 12 de 12 líneas reales.** P.ej. `15448\|4500322939`, `2150\|4700143953` |
| `crossdocking_group` | **Idéntico al `group_uuid` guardado**, verificado sobre los dos formatos heredados: `2026-07-14T08:06:52.939467` y `INT-2026-BF01DD` |
| `crossdocking_order` | **Cambia** (previsto): `Str::uuid()` de 36 chars en vez del `DateTime.now()` del móvil |
| `internal_order` | **Cambia** (previsto): `order.code` (`INT-2026-E7B1FA`) en vez del timestamp no persistido |

La divergencia que se temía en `reception_line` (líneas sin `article_id`, recepciones sin
`n_pedido` ni `id_albaran`) **no se materializa**: en preprod hay 0 de 12 líneas sin `article_id`
y 0 de 11 recepciones sin ninguno de los dos campos. Son exactamente los dos casos donde las
reglas difieren, así que **preprod no demuestra el caso malo** — ver § 11.

**Otras comprobaciones:**

- `sga_article_transfers.group_uuid` es `varchar(255)`: el uuid de 36 caracteres entra de sobra.
- `POST /render` de `crossdocking_order` **no persiste**: 0 traslados con el uuid generado.
- `vehicle_plate` aparece en el HTML del albarán.
- QR embebido como `data:image/svg+xml;base64,…`.
- `page_break` correcto por tipo: albarán `copies=2` → 2 saltos; etiqueta `copies=3` → 1 salto.
- La etiqueta de 101 × 76 **sigue usando `inline-flex`**; el albarán no.

## 10. Migración pendiente en la app

1. `printSgaQrLabel()` (`lib/components/sga_qr_label_printer.dart`) deja de hardcodear el
   `PdfPageFormat` y lo construye desde `/types` (cacheado) o desde `X-Label-*-Mm`.
2. Nueva función hermana para `source: "payload"`: `POST /render` con `postJsonDio()`, leer
   `jsonDecode(res.data)['data']`, guardar el `group_uuid` e imprimir el `html`.
3. `sga_location_unified_form.dart`: borrar `_printQr()` (~280 líneas de `pw.*`) y dejar de
   generar el `group_uuid` en `_onStepContinue()`; pasa a venir del backend.
4. `sga_picking.dart`: borrar `_printQr()` (~195 líneas) y la generación local de `_qrData`.
5. `sga_etiquet_list.dart`: pasar a `crossdocking_group` con el `group_uuid` del grupo.
6. `SgaQrCopiesDialog`: acotar el selector con el `max_copies` del tipo.
7. Tras eso, `qr_flutter` y `pdf` solo quedarían en uso en `sga_list_qr_report.dart`.

> `sga_expedition_providers.dart:201` genera su `group_uuid` como `millisecondsSinceEpoch`, un
> tercer formato. No imprime albarán, así que queda fuera de esta migración, pero conviene
> unificarlo cuando se toque esa pantalla.

## 11. Validaciones de campo pendientes

- [ ] **Contenido del QR de picking.** Pasa de un timestamp inservible a `order.code`. Confirmar
      con almacén que es lo que el escáner debe leer.
- [ ] **`reception_line` contra datos de producción.** En preprod coincide al 100%, pero no hay
      ninguna línea sin `article_id` ni ninguna recepción sin `n_pedido`/`id_albaran`, que son los
      dos casos donde la regla del backend difiere de la que usaba la app. Repetir la comparación
      contra prod antes de publicar.
- [ ] **`inline-flex` en el WebView de las PDA.** Verificado en Chrome de escritorio; es el punto
      frágil del render en dispositivo. Un QR o una columna que no pinte es un fallo silencioso.
- [ ] **Impresión en dispositivo real** contra la impresora de almacén, comparando una etiqueta y
      un albarán impresos desde la web y desde la app.
- [ ] **`GET /types` y el backoffice web:** confirmar que el cambio de lista de strings a objetos
      no rompe nada en el front.
