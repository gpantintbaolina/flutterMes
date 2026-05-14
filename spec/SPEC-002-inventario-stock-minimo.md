---
id: SPEC-002
title: Inventario de stock mínimo en procesos SGA
created_at: 2026-05-12T00:00:00
status: draft
---

# SPEC-002: Inventario de stock mínimo en procesos SGA

## Descripción

Cuando el usuario realiza operaciones que reducen el stock de artículos en el módulo SGA (Cross Docking y Picking), el sistema debe detectar automáticamente qué artículos quedarán por debajo de su stock mínimo definido y presentar un flujo de inventario físico antes de continuar. Este flujo permite al operario validar o corregir las cantidades reales en cada ubicación, y enviar los ajustes al backend mediante un endpoint dedicado.

La lógica aplica a dos pantallas:
- `sga_location_unified_form.dart` — proceso de Cross Docking (no aplica a Ubicación Interna).
- `sga_picking.dart` — proceso de Picking (consumo interno y traslado).

Un artículo se excluye del flujo si su campo `article['checked_at']` indica que fue verificado hace menos de 24 horas.

## Contexto y Motivación

El módulo SGA (Sistema de Gestión de Almacén) necesita garantizar que los operarios sean alertados cuando una operación de salida de stock deja una ubicación por debajo del umbral mínimo configurado por artículo. En lugar de un simple aviso informativo, se requiere un proceso activo de inventario físico: el operario confirma si la ubicación tiene la cantidad que el sistema dice, y si no, informa la cantidad real para que el sistema la ajuste.

Esto permite mantener la integridad del inventario en tiempo real y detectar discrepancias entre stock físico y stock del sistema en el momento en que se producen movimientos.

## Análisis Técnico

### Componentes creados

**`lib/components/min_stock_inventory_sheet.dart`**

Widget `MinStockInventorySheet` (StatefulWidget público, reutilizable) que implementa el bottom sheet de inventario. Recibe una lista de artículos bajo mínimo con estructura normalizada. Internamente gestiona:

- `PageController` para el carrusel de artículos.
- `List<bool?> _validations` — estado de validación por artículo (`null` = pendiente, `true` = confirma stock, `false` = corrige).
- `List<List<TextEditingController>> _correctedControllers` — una lista de controllers por artículo, con un controller por slot dentro de ese artículo.
- `bool _loadingSubmit` — estado de carga del guardado.

Al guardar (`_guardarInventarioMinStock`):
1. Itera solo artículos con `_validations[i] == false`.
2. Por cada artículo construye `slotsData` con los slots que tengan cantidad corregida introducida y `slotId` válido.
3. Realiza **una sola llamada** `POST /api/v1/sga/inventory/update-stock` con el payload:
   ```json
   {
     "warehouse_id": 1,
     "articles_data": [
       { "article_id": 5, "slots": [{"id_slot": 10, "quantity": 6.0}] }
     ]
   }
   ```
   `articles_data` se serializa como string JSON (`jsonEncode`) en `FormData`.
4. Hace `Navigator.pop(true)` al éxito para que el caller sepa que hubo guardado y recargue datos.

Widget auxiliar `MinStockStatCell` para mostrar las 3 celdas de estadística (stock sistema / tras operación / mínimo).

### Estructura del item pasado al sheet

```dart
{
  'articleId': dynamic,         // article_id
  'name': String,               // article['short_desc']
  'code': String,               // article['sku_code']
  'systemQty': double,          // suma de stock en todos los slots del artículo
  'remainingQty': double,       // systemQty - suma de cantidades seleccionadas
  'minStock': num,              // slot['article']['min_stock'] ?? article['min_stock']
  'warehouseId': dynamic,       // _selectedWarehouse del caller
  'slots': [
    {
      'slotCode': String,        // slot['code']
      'slotId': dynamic,         // slot['id']
      'stockQty': double,        // stock actual en ese slot
      'selectedQty': double,     // cantidad a mover/recoger de ese slot
    }
  ]
}
```

### Lógica de detección — `_getBelowMinStockItems` (Cross Docking)

Ubicación: `_SgaLocationUnifiedFormState` en `sga_location_unified_form.dart`.

Algoritmo:
1. Inicializa `DateTime now` y `Set skippedArticles`.
2. Para cada `stock` en `_stocks`:
   - Si `articleId` está en `skippedArticles`, salta.
   - Lee `article['checked_at']`; si no es null y `now.difference(checkedAt).inHours < 24`, añade a `skippedArticles` y salta.
   - Agrupa por `articleId` acumulando `systemQty` y `remainingQty = stockQty - selectedQty`.
   - Añade entrada de slot con `slotId` y cantidades.
3. Filtra artículos donde `remainingQty <= minStock`.

Se invoca en `_onStepContinue` al transicionar del paso 1 al paso 2, **solo cuando `_tipo == 'cross'`**.

### Lógica de detección — `_getBelowMinStockItemsFromLines` (Picking)

Ubicación: `_SgaPickingState` en `sga_picking.dart`.

Idéntica en estructura. Diferencias:
- Fuente de datos: líneas activas (`status != 'cancelled'`) del `_orderDetail`.
- `stockQty` = `line['available_stock']`.
- `pickedQty` = valor del controller `_lineControllers[lineId]`.
- `articleId` = `line['article_id'] ?? article?['id']`.

Se invoca en `_completeOrder` antes de la llamada al endpoint de completar orden. Aplica a consumo interno y traslado.

### Recarga tras guardado

Ambos callers capturan `bool? saved = await showModalBottomSheet<bool>(...)`:

- **Cross Docking**: si `saved == true`, llama `_fetchStocks()` para refrescar cantidades del paso 1 antes de avanzar al paso 2.
- **Picking**: si `saved == true`, llama `_refreshOrderDetail()` (método nuevo en `_SgaPickingState`) que re-fetcha `GET /api/v1/sga/internal/orders/{id}` y actualiza `_orderDetail` en estado, refrescando `available_stock` de las líneas.

### Exclusión por `checked_at`

`article['checked_at']` es un timestamp string (`"2025-12-23 17:30:56"`) o `null`.
- `null` → el artículo participa en el chequeo.
- Timestamp con `< 24h` de antigüedad respecto a `DateTime.now()` → artículo excluido (`skippedArticles`).
- Timestamp con `>= 24h` → artículo participa.

### Endpoint backend

`POST /api/v1/sga/inventory/update-stock`

Recibe `article_id`, `warehouse_id` y `slots_data` (JSON string de array `[{id_slot, quantity}]`).
Internamente usa `SgaLocationSlotStock::setStock()` y registra un movimiento de ajuste por inventario por cada slot.

### UI del bottom sheet

- `SafeArea` como raíz, `Container` con `borderRadius` superior redondeado.
- Drag handle + header con título, ícono `inventory_2_outlined` y botón de cierre.
- `PageView.builder` con altura fija de 340px como carrusel.
- Indicadores de página animados (`AnimatedContainer`) visibles solo si hay más de 1 artículo.
- Por página (artículo):
  - Código SKU en chip monospace + nombre.
  - Bloque naranja con 3 celdas: "Stock sistema", "Tras recogida", "Stock mínimo".
  - Lista de slots con código de ubicación, stock actual y cantidad a extraer.
  - Pregunta de validación dinámica:
    - 1 slot: `"¿La posición [código] tiene X unidades?"`
    - N slots: `"¿Las N posiciones tienen las cantidades indicadas?"`
  - Botones **Sí** (verde) / **No** (rojo).
  - Si **No**: un `TextField` por slot con label `"Cant. real en [código] (sistema: X)"`.
- Botón "Guardar inventario" habilitado solo cuando todos los artículos están validados (`_allValidated`). Muestra spinner mientras carga.

## Plan de Implementación

### Archivos creados
- `lib/components/min_stock_inventory_sheet.dart` — widget reutilizable `MinStockInventorySheet` + `MinStockStatCell`.

### Archivos modificados
- `lib/pages/sga_location_unified_form.dart`
  - Import de `min_stock_inventory_sheet.dart`.
  - Método `_getBelowMinStockItems()` con exclusión por `checked_at` y enriquecimiento de datos (`slotId`, `warehouseId`).
  - `_onStepContinue`: muestra el sheet, recarga stocks si `saved == true`.
- `lib/pages/sga_picking.dart`
  - Import de `min_stock_inventory_sheet.dart`.
  - Método `_getBelowMinStockItemsFromLines()` con exclusión por `checked_at` y enriquecimiento de datos.
  - Método `_refreshOrderDetail()` para re-fetch del detalle de la orden.
  - `_completeOrder`: muestra el sheet, llama `_refreshOrderDetail` si `saved == true`.

### Pasos ordenados
1. Crear `lib/components/min_stock_inventory_sheet.dart` con `MinStockInventorySheet` y `MinStockStatCell`.
2. Implementar `_getBelowMinStockItems` en `sga_location_unified_form.dart` con agrupación por artículo, cálculo de restante, exclusión por `checked_at`, inclusión de `slotId` y `warehouseId`.
3. Integrar el sheet en `_onStepContinue` (paso 1 → 2, solo Cross Docking) con recarga condicional de stocks.
4. Implementar `_getBelowMinStockItemsFromLines` en `sga_picking.dart` con la misma lógica adaptada a líneas de orden.
5. Añadir `_refreshOrderDetail` en `_SgaPickingState`.
6. Integrar el sheet en `_completeOrder` (Picking) con recarga condicional del detalle.
7. Implementar `_guardarInventarioMinStock` con llamada real a `POST /api/v1/sga/inventory/update-stock` (payload agrupado, una sola llamada).
8. Verificar que `Navigator.pop(true)` propaga el resultado al caller.

## Criterios de Aceptación

- [ ] En Cross Docking (paso 1 → 2), si algún artículo seleccionado queda con stock `<= min_stock`, se muestra el sheet de inventario antes de avanzar.
- [ ] En Picking (consumo interno y traslado), si alguna línea activa queda con stock `<= min_stock`, se muestra el sheet antes de completar la orden.
- [ ] Artículos con `checked_at` no nulo y antigüedad `< 24h` no aparecen en el sheet.
- [ ] El mismo artículo en múltiples slots/líneas se agrupa correctamente: la comparación con `min_stock` es sobre el total del artículo, no por slot individual.
- [ ] El carrusel navega correctamente entre artículos; los dots se muestran solo si hay más de 1.
- [ ] El botón "Sí" marca validación positiva; "No" despliega un `TextField` por cada slot del artículo con su código y cantidad del sistema como referencia.
- [ ] "Guardar inventario" se habilita únicamente cuando todos los artículos tienen validación (Sí o No).
- [ ] Al guardar, se llama a `POST /api/v1/sga/inventory/update-stock` una sola vez con todos los artículos marcados "No" que tengan al menos un slot con cantidad corregida.
- [ ] Artículos marcados "Sí" o "No" sin cantidad corregida en ningún slot no generan llamada al endpoint.
- [ ] Tras guardar con éxito:
  - Cross Docking: `_fetchStocks()` recarga el listado de stocks antes de avanzar al paso 2.
  - Picking: `_refreshOrderDetail()` recarga el detalle de la orden.
- [ ] Si el sheet se cierra sin guardar (botón X), el flujo continúa sin recargar datos.
- [ ] El botón de guardado muestra spinner durante la llamada y se desactiva para evitar doble envío.

## Notas

- El campo `slotId` (`slot['id']`) se incluye en cada entrada de slot del item para poder construir el payload del endpoint. Si un slot no tiene `id`, su corrección se omite silenciosamente.
- `warehouseId` se toma del primer artículo con corrección (`warehouseId ??= item['warehouseId']`), asumiendo que todos los artículos del mismo proceso pertenecen al mismo almacén.
- `articles_data` se serializa con `jsonEncode` y se envía como campo string en `FormData`, no como JSON body directo, para consistencia con el resto de endpoints del proyecto que usan `postDio` con `FormData`.
- El formato de `checked_at` esperado es `"YYYY-MM-DD HH:MM:SS"`, compatible con `DateTime.tryParse()` de Dart.
- La exclusión por `checked_at` se aplica por `articleId` usando un `Set<dynamic> skippedArticles` para evitar re-evaluar el mismo artículo al aparecer en múltiples slots o líneas.
- El flujo de inventario es informativo/correctivo pero no bloqueante para el proceso principal: si no hay artículos bajo mínimo (o todos tienen `checked_at` reciente), el flujo continúa directamente sin mostrar el sheet.
