---
id: SPEC-007
title: SGA Inventory Tasks Flutter — casuísticas de ejecución, hallazgos inesperados y guardado incremental
created_at: 2026-05-21T00:00:00
status: done
---

# SPEC-007: SGA Inventory Tasks Flutter — casuísticas de ejecución, hallazgos inesperados y guardado incremental

## Descripción

Refactor de la capa Flutter del módulo SGA Inventory Tasks (entregado en SPEC-006) para alinearla con el rediseño backend de SPEC-017. El objetivo es transformar la pantalla de orden de trabajo, hoy un `ListView` plano agrupado por slot, en un **router de layouts** que selecciona la UX óptima para cada una de las 5 casuísticas operativas que el backend ahora distingue:

| # | slot_scope | article_scope | mode | layout backend | Widget Flutter |
|---|---|---|---|---|---|
| 1 | all | all | blind | `slots_first` | `SlotsFirstLayout` |
| 1' | all | all | informed | `slots_first` | `SlotsFirstLayout` |
| 2 | all | specific | blind | `articles_first` | `ArticlesFirstLayout` |
| 2' | all | specific | informed | `articles_first` | `ArticlesFirstLayout` |
| 3 | specific | all | blind | `slots_first` | `SlotsFirstLayout` |
| 3' | specific | all | informed | `slots_first` | `SlotsFirstLayout` |
| 4 | specific | specific | blind | `pairs` | `PairsLayout` |
| 5 | specific | specific | informed | `slots_first` | `SlotsFirstLayout` |

Además, el refactor introduce:

1. **Botón flotante "Añadir artículo encontrado"** disponible en los 3 layouts. Abre un modal con dos pickers (slot, artículo) basados en los endpoints de búsqueda `GET /{id}/searchable-slots` y `GET /{id}/searchable-articles`, más cantidad y notas opcionales.
2. **Guardado incremental** con debounce 400 ms: cada cambio de cantidad/notas dispara `POST /{id}/results`, y cada "no cuento este ítem" sobre un entry persistido dispara `DELETE /{id}/results/{resultId}`. La pantalla deja de acumular trabajo en memoria hasta el `submit` final.
3. **Rehidratación al reabrir la tarea**: la nueva respuesta de `GET /{id}/work-order` trae `my_results[]` con las entradas previas del operario autenticado; se mezclan con la planificación al construir el estado local.
4. **`submit` como flush vacío**: `POST /{id}/submit` se llama con `{ "counts": [] }`; toda la persistencia ya viaja vía `/results`.
5. **Distinción visual de hallazgos inesperados**: entries con `is_unexpected = true` (calculado por backend) llevan un chip "Encontrado" o icono diferenciado en el layout activo.

El backend de SPEC-017 está **completo y desplegado** (migraciones + endpoints `searchable-articles`, `searchable-slots`, `POST /results`, `DELETE /results/{id}`, refactor de `workOrder` y `submit`). Este spec cubre exclusivamente la parte Flutter.

## Contexto y Motivación

SPEC-006 dejó el flujo de inventario funcionando end-to-end en Flutter pero con una UX única (lista plana de pares `(slot, artículo)` agrupada por slot) que no se adapta a la operativa real:

- Cuando la tarea cubre **todos los slots y artículos** del almacén, el operario no quiere recorrer una lista pre-construida; quiere ir a un slot y declarar qué hay.
- Cuando la tarea apunta a **artículos concretos** (`article_scope = specific`), el flujo natural es "tengo esta lista de artículos a contar, ¿dónde están?".
- Cuando ambas dimensiones son `specific`, mostrar el producto cartesiano `slots × artículos` no refleja que el operario tiene **dos listas independientes** que debe emparejar.
- En modo `informed`, la información teórica debe acompañar al ítem como contexto integrado, no como un campo más.
- El operario encuentra a menudo cosas **no planificadas** (artículos donde el sistema no esperaba o donde la tarea no contemplaba): hoy no hay forma de registrarlo desde la app.
- Si la app se cierra a media tarea, **todo el trabajo se pierde** porque solo se persiste en el `submit` final. En almacenes con cientos de ítems este coste es inaceptable.

SPEC-017 backend resolvió todo lo anterior cambiando la forma de la API. Este spec traslada esos cambios a la app: nuevos modelos, layouts especializados, controlador con debounce, modal compartido, pickers reutilizables y rehidratación.

Pertenece al módulo **SGA** (Gestión de almacenes) y completa el ciclo de ejecución de inventarios físicos cuyo CRUD de planificación vive en SPEC-015 backend y cuya capa de ejecución inicial se entregó en SPEC-006 (Flutter) + SPEC-016 (backend).

## Análisis Técnico

### Estado actual

- `lib/pages/sga_inventory_work_order.dart` (501 líneas) construye `_CountEntry` privado, `_ListRow` privado, parsea `items[]` plano y renderiza un `ListView.builder` con cabeceras de slot intercaladas. Toda la persistencia ocurre en `_submitAll()` con un único `POST /submit { counts: [...] }`.
- `lib/interfaces_backend/sga_inventory_task.dart` define `WorkOrderTask`, `WorkOrderItem`, `InventoryTaskSummary` e `InventoryProgress`. No hay `WorkOrderResponse` ni layouts ni preloaded data.
- `lib/pages/sga_inventory_tasks.dart` (listado "Mis tareas") y `lib/pages/sga_inventory_submit_result.dart` (resultado del envío) **no requieren cambios** por este spec — solo la pantalla de orden de trabajo y sus dependencias.
- No existe ninguna carpeta `lib/components/sga_inventory/` aún; se crea con este spec.
- `RoutesV2.sgaInventoryWorkOrder` y `RoutesV2.sgaInventorySubmitResult` ya existen (`lib/config/routes.dart:178-186`) y se mantienen.

### Cambios principales en la respuesta del backend

`GET /v1/sga/inventory-tasks/{id}/work-order` deja de devolver `items[]` plano y pasa a:

```json
{
  "success": true,
  "data": {
    "task": { "id", "mode", "slot_scope", "article_scope", "status", "notes", "warehouse": {...}, "my_submitted_at" },
    "layout": "slots_first" | "articles_first" | "pairs",
    "slots": [ { "id", "code", "denominacion", "dependency", "preloaded_articles": [...] } ],
    "articles": [ { "id", "sku_code", "short_desc", "preloaded_slots": [...] } ],
    "my_results": [ { "id", "slot_id", "article_id", "quantity", "notes", "is_unexpected", "counted_at" } ],
    "available_articles_endpoint": "/v1/sga/inventory-tasks/1/searchable-articles",
    "available_slots_endpoint":    "/v1/sga/inventory-tasks/1/searchable-slots"
  }
}
```

En modo `blind`, los arrays `preloaded_*` y los `current_quantity` no se incluyen.

### Nuevos endpoints a consumir

| Verbo | Path | Uso en Flutter |
|---|---|---|
| `GET` | `/v1/sga/inventory-tasks/{id}/searchable-slots?q=&limit=` | Picker de slot del modal "Añadir artículo encontrado" |
| `GET` | `/v1/sga/inventory-tasks/{id}/searchable-articles?q=&limit=` | Picker de artículo del modal |
| `POST` | `/v1/sga/inventory-tasks/{id}/results` | Upsert por entrada (debounced) |
| `DELETE` | `/v1/sga/inventory-tasks/{id}/results/{resultId}` | Borrar entrada al marcar "no cuento este ítem" |

`POST /v1/sga/inventory-tasks/{id}/submit` mantiene la URL pero se invoca con `{ "counts": [] }`.

### Modelos a introducir / ampliar en `lib/interfaces_backend/sga_inventory_task.dart`

```dart
enum WorkOrderLayout { slotsFirst, articlesFirst, pairs }

class WorkOrderResponse {
  final WorkOrderTask task;
  final WorkOrderLayout layout;
  final List<WorkOrderSlot> slots;
  final List<WorkOrderArticle> articles;
  final List<MyResult> myResults;
  factory WorkOrderResponse.fromJson(Map<String, dynamic> json) { ... }
}

class WorkOrderSlot {
  final int id;
  final String code;
  final String? denominacion;
  final String? dependency;
  final List<PreloadedArticle> preloadedArticles;
}

class PreloadedArticle {
  final int articleId;
  final String skuCode;
  final String shortDesc;
  final double? currentQuantity;
}

class WorkOrderArticle {
  final int id;
  final String skuCode;
  final String shortDesc;
  final List<PreloadedSlot> preloadedSlots;
}

class PreloadedSlot {
  final int slotId;
  final String slotCode;
  final String? slotDenominacion;
  final double? currentQuantity;
}

class MyResult {
  final int id;
  final int slotId;
  final int articleId;
  final double quantity;
  final String? notes;
  final bool isUnexpected;
  final DateTime? countedAt;
}
```

`WorkOrderItem` (modelo plano de SPEC-006) **se conserva** pero deja de usarse en la pantalla de work order; queda como modelo legacy por si otro consumidor lo necesita. Si tras el refactor no hay otros consumidores, se elimina.

### `CountEntry`: del private al public

El `_CountEntry` privado de `sga_inventory_work_order.dart` se promueve a clase pública `CountEntry` en `lib/interfaces_backend/sga_inventory_task.dart` y se amplía:

```dart
class CountEntry {
  int? remoteId;            // id en sga_inventory_task_results tras POST /results
  final int slotId;
  final String slotCode;
  final String? slotDenominacion;
  final int articleId;
  final String skuCode;
  final String shortDesc;
  final double? currentQuantity;
  bool included;            // false → marcado "no cuento"
  bool isUnexpected;        // poblado por backend en /results.response y /work-order.my_results
  bool saving;              // true mientras el debounce está pendiente o request en vuelo
  String? saveError;        // mensaje del último POST /results fallido (null si ok)
  final TextEditingController quantityController;
  final TextEditingController notesController;
  bool showNotes;
}
```

### Patrón del controlador de entradas

`lib/services/sga_inventory_entries_controller.dart` — `ChangeNotifier` que orquesta:

- `Map<(int slotId, int articleId), CountEntry> _entries` — claves compuestas.
- `Timer? _debounceTimers[pairKey]` — debounce de 400 ms por entrada.
- Cola de upsert: `Future<void> _persist(CountEntry e)` que llama `POST /results`, actualiza `e.remoteId`, `e.isUnexpected`, `e.saving = false`, `e.saveError = null`.
- `Future<void> _delete(CountEntry e)`: si `e.remoteId != null`, llama `DELETE /results/{remoteId}` y pone `e.remoteId = null`. Se invoca cuando se marca `included = false`.
- `void hydrateFromMyResults(List<MyResult>)` — al cargar la work order, mapea cada `MyResult` a su `CountEntry` correspondiente por `(slotId, articleId)` rellenando `remoteId`, `quantity`, `notes`, `isUnexpected`. Si un `MyResult` no tiene `CountEntry` correspondiente (caso típico: hallazgo inesperado), crea uno nuevo con `isUnexpected = true`.
- `CountEntry upsertUnexpected({slotId, slotCode, articleId, skuCode, shortDesc, quantity, notes})` — usado por el modal; crea o reutiliza el `CountEntry` y dispara persistencia inmediata (sin debounce).
- `dispose()` cancela timers y libera `TextEditingController`s.

Se instancia local a la pantalla (`ChangeNotifierProvider.value` en el árbol de `SgaInventoryWorkOrder`), **no global**, para que se libere al salir y no contamine otras tareas.

### Layouts

Cada layout es un `StatelessWidget` que consume `WorkOrderResponse` + `InventoryEntriesController` (vía `Provider.of` o `Consumer`).

**`slots_first_layout.dart`** (casos 1, 1', 3, 3', 5):
- `ListView.builder` de `WorkOrderSlot`.
- Cada slot es un `ExpansionTile`/`Card` expandible con:
  - Header: `code · denominacion · dependency`.
  - Body: lista de `preloadedArticles` (vacío en blind) renderizados como filas editables.
  - Botón "Añadir artículo a este slot" que abre `AddUnexpectedItemDialog` con el `slot_id` pre-fijado.
  - Si hay `CountEntry` con `isUnexpected = true` para este slot que no estaban en `preloadedArticles`, se renderizan al final como entradas adicionales.

**`articles_first_layout.dart`** (casos 2, 2'):
- `ListView.builder` de `WorkOrderArticle`.
- Cada artículo es un `ExpansionTile`/`Card` con:
  - Header: `sku_code · short_desc`.
  - Body: lista de `preloadedSlots` (vacío en blind) como filas editables, donde cada fila representa una entrada por slot.
  - Botón "Añadir slot a este artículo" que abre `AddUnexpectedItemDialog` con el `article_id` pre-fijado.

**`pairs_layout.dart`** (caso 4):
- Dos secciones (`Column`):
  - Lista de slots como `Chip`s o `Card`s compactos (sin edición directa).
  - Lista de artículos como `Chip`s o `Card`s compactos.
- Botón principal "Registrar hallazgo" que abre un modal donde se elige un slot y un artículo **de las listas locales** (sin necesidad de buscar). Cantidad obligatoria, notas opcionales.
- Las entradas registradas se muestran como tarjetas debajo con `slot.code → article.sku — qty`.

### Modal compartido

`lib/components/sga_inventory/add_unexpected_item_dialog.dart` — `Dialog` con dos pickers reutilizables, cantidad y notas. Devuelve un `Map<String, dynamic>` con los datos del nuevo entry o `null` si se cancela.

Recibe parámetros opcionales `preselectedSlotId` y `preselectedArticleId` para los flujos donde el slot o el artículo ya está fijado (botones contextuales dentro de los layouts `slots_first` y `articles_first`).

### Pickers reutilizables

- `lib/components/sga_inventory/slot_search_picker.dart` — `StatefulWidget` con `TextField` y debounce 300 ms sobre `GET /searchable-slots?q=`. `ListView` de resultados con `slot.code` + `denominacion`. Callback `onSelected(slot)`.
- `lib/components/sga_inventory/article_search_picker.dart` — equivalente sobre `GET /searchable-articles?q=`.

Ambos aceptan el `taskId` para construir la URL y un `placeholder` configurable.

### Indicador visual de estado por entrada

Cada `CountEntry` se renderiza con:

- **Sin guardar aún** (`saving = false`, `remoteId == null`): apariencia normal.
- **Guardando** (`saving = true`): pequeño `CircularProgressIndicator` de 12px junto al campo de cantidad.
- **Guardado OK** (`saving = false`, `remoteId != null`, `saveError == null`): `Icon(Icons.check_circle_outline, size: 14, color: Colors.green)` discreto.
- **Error** (`saveError != null`): `IconButton(Icons.error_outline, color: Colors.red)` que al pulsarse reintenta el `POST /results` y muestra el mensaje de error en un `Tooltip`.
- **Hallazgo inesperado** (`isUnexpected = true`): `Chip(label: 'Encontrado', avatar: Icon(Icons.add_circle_outline))` al lado del SKU.

### Patrones del proyecto a reutilizar

| Patrón | Dónde existe | Cómo aplicar aquí |
|---|---|---|
| `GetHttpClientCustom.getDio()` / `postJsonDio()` | `lib/services/httpClient.dart` | Todas las llamadas a los 4 endpoints nuevos + `/submit` |
| `BaseAppBar` con `goBackBool: true` | `lib/components/app_bar.dart` | AppBar de la pantalla de work order y del modal |
| `snackBarFinalError` / `snackBarFinalSuccessful` | `lib/final/snack_bar.dart` | Feedback en errores de `POST /results` y al enviar |
| `Consumer<ConnectivityProvider>` | provider pattern | Guard de conectividad (deshabilitar FAB si offline) |
| `RoutesV2` | `lib/config/routes.dart` | Navegación a `SgaInventorySubmitResult` tras `submit` (sin cambios) |
| `errorMessage(DioException)` | `lib/final/error_message.dart` | Extraer mensajes de error de las requests |
| `Provider` / `ChangeNotifierProvider` | `main.dart` | Inyectar `InventoryEntriesController` local al árbol de la pantalla |

### Riesgos y restricciones

- **Performance con cientos de slots/artículos**: en `slots_first` con un almacén de 500+ slots, el `ListView.builder` debe evitar reconstruir todo el árbol al cambiar una sola cantidad. Solución: cada fila editable debe estar envuelta en un `Selector<InventoryEntriesController, CountEntry>` o equivalente para que solo se redibuje su propio `CountEntry`. Evitar `Consumer` global en el `ListView.builder`.
- **Race condition de debounce**: si el usuario escribe rápido en dos campos distintos y el primer `POST /results` está en vuelo cuando el segundo entra al debounce, ambos deben procesarse correctamente. El `Map<pairKey, Timer>` por entrada evita el cross-talk; cada entrada tiene su propia cola.
- **DELETE sobre entry sin `remoteId`**: si el usuario marca "no cuento" antes de que el primer `POST /results` haya devuelto el `remoteId`, hay que esperar a que termine el upsert pendiente antes de lanzar el `DELETE`. Solución: el controlador encadena `delete()` tras el `persist()` pendiente si lo hay.
- **Hallazgos duplicados**: si el operario añade dos veces el mismo `(slot, article)` vía el modal, el backend hace upsert idempotente. El controlador debe detectar el caso y actualizar el `CountEntry` existente en lugar de crear duplicado.
- **Modo blind sin `preloaded_*`**: los layouts deben renderizar correctamente con arrays vacíos en `preloaded_articles` / `preloaded_slots`. En `slots_first blind`, cada slot solo expone el botón "Añadir artículo a este slot" porque no hay artículos preasignados.
- **`MyResult` huérfano**: un `my_results[]` puede contener entradas que ya no encajan con la planificación (p.ej., el operario añadió un hallazgo inesperado en una sesión previa). La rehidratación debe crear `CountEntry` independientes en lugar de fallar al no encontrar correspondencia.
- **Cambio breaking de la respuesta `/work-order`**: clientes en producción con la versión SPEC-006 dejarán de funcionar tras el deploy backend de SPEC-017. Coordinar el release de esta versión Flutter con la habilitación del nuevo backend en cada tenant.
- **Conectividad inestable**: el guardado incremental asume conexión. Si la red se cae, cada `POST /results` falla y queda marcado `saveError`. **No** se implementa cola persistente offline en este spec; queda explícito en las Notas.

### Modificaciones a `sga_inventory_work_order.dart`

- Eliminar las clases privadas `_CountEntry` y `_ListRow`.
- Reemplazar `_loadWorkOrder()` para parsear a `WorkOrderResponse` y construir `CountEntry` mezclando planificación + `my_results[]`.
- Cambiar `build()`: el `body` pasa a hacer `switch (_response.layout)` y devolver el widget de layout correspondiente.
- Añadir `FloatingActionButton.extended` con texto "Añadir artículo encontrado" y `Icons.add_location_alt_outlined`, presente en todos los layouts.
- Adaptar `_submitAll()`:
  - Eliminar el bucle de validación + construcción de `counts`.
  - Esperar a que cualquier debounce pendiente termine (`await _controller.flushPending()`).
  - Llamar `POST /submit { "counts": [] }`.
  - Mantener la navegación a `SgaInventorySubmitResult` con la respuesta.
- `dispose()` ahora delega al controlador.

## Plan de Implementación

### Archivos a crear

- `lib/services/sga_inventory_entries_controller.dart` — `ChangeNotifier` con debounce, persistencia incremental y rehidratación.
- `lib/components/sga_inventory/slots_first_layout.dart` — widget de layout para casos 1, 1', 3, 3', 5.
- `lib/components/sga_inventory/articles_first_layout.dart` — widget de layout para casos 2, 2'.
- `lib/components/sga_inventory/pairs_layout.dart` — widget de layout para caso 4.
- `lib/components/sga_inventory/add_unexpected_item_dialog.dart` — modal compartido del FAB.
- `lib/components/sga_inventory/slot_search_picker.dart` — picker de slot con debounce y `GET /searchable-slots`.
- `lib/components/sga_inventory/article_search_picker.dart` — picker de artículo con debounce y `GET /searchable-articles`.
- `lib/components/sga_inventory/entry_row.dart` — widget reutilizable que renderiza una fila editable de `CountEntry` con cantidad, notas, toggle "no cuento", chip "Encontrado" e indicador de guardado/error.

### Archivos a modificar

- `lib/interfaces_backend/sga_inventory_task.dart` — añadir `WorkOrderLayout`, `WorkOrderResponse`, `WorkOrderSlot`, `PreloadedArticle`, `WorkOrderArticle`, `PreloadedSlot`, `MyResult`, y promover `CountEntry` a clase pública con `remoteId`, `isUnexpected`, `saving`, `saveError`, `TextEditingController`s. Mantener (por ahora) `WorkOrderItem` como modelo legacy.
- `lib/pages/sga_inventory_work_order.dart` — sustituir clases privadas, parseo y `build()` por el nuevo flujo con router de layouts, FAB, controlador y `submit` con flush vacío.

### Pasos ordenados

1. **Modelos** — Ampliar `lib/interfaces_backend/sga_inventory_task.dart` con `WorkOrderLayout`, `WorkOrderResponse.fromJson`, `WorkOrderSlot`, `PreloadedArticle`, `WorkOrderArticle`, `PreloadedSlot`, `MyResult`. Promover `CountEntry` a clase pública con los nuevos campos (`remoteId`, `isUnexpected`, `saving`, `saveError`).

2. **Controlador** — Crear `lib/services/sga_inventory_entries_controller.dart` como `ChangeNotifier`. Implementar:
   - `Map<(int, int), CountEntry> entries` (clave `(slotId, articleId)`).
   - `void updateQuantity(CountEntry, String)` y `void updateNotes(CountEntry, String)` con debounce 400 ms.
   - `Future<void> persist(CountEntry)` que llama `POST /results` y maneja respuesta.
   - `Future<void> delete(CountEntry)` que llama `DELETE /results/{remoteId}` si existe.
   - `Future<void> toggleIncluded(CountEntry, bool)` — si pasa a `false`, dispara `delete()`; si vuelve a `true`, recupera estado vacío.
   - `void hydrateFromResponse(WorkOrderResponse)` — construye entries a partir de slots/articles + preloaded + my_results.
   - `Future<CountEntry> registerUnexpected({slotId, slotCode, ..., articleId, skuCode, shortDesc, quantity, notes})` — persistencia inmediata.
   - `Future<void> flushPending()` — espera a que terminen todos los debounces antes del `submit`.
   - `dispose()` cancela timers y libera controllers de texto.

3. **Pickers reutilizables** — Crear `slot_search_picker.dart` y `article_search_picker.dart`. Cada uno es un `StatefulWidget` con `TextField` que dispara `GET /searchable-{slots,articles}?q=` con debounce 300 ms; `ListView` de resultados con callback `onSelected`. Manejar estados loading/error/empty.

4. **Modal "Añadir artículo encontrado"** — Crear `add_unexpected_item_dialog.dart` como `Dialog` con título, los dos pickers, campo cantidad (`numberWithOptions(decimal: true)`), campo notas opcional, botones Cancelar/Confirmar. Aceptar `preselectedSlotId` y `preselectedArticleId` para los botones contextuales. Al confirmar, llama `controller.registerUnexpected(...)` y cierra.

5. **Fila de entrada reutilizable** — Crear `entry_row.dart` que recibe un `CountEntry` y el controlador, renderiza:
   - SKU + descripción + (en informed) "Stock actual: X".
   - Campo cantidad (controlado vía controller del `CountEntry`).
   - Botón toggle "No cuento este ítem" / "Contar".
   - Botón "Añadir nota" expandible.
   - Chip "Encontrado" si `isUnexpected`.
   - Indicador de `saving` / `saveError` con retry.

6. **`slots_first_layout.dart`** — `ListView.builder` sobre `response.slots`. Cada slot es un `Card` con header (code · denominacion · dependency) y body con `preloaded_articles.map((p) => EntryRow(...))` + entries `isUnexpected` para este slot. Botón "Añadir artículo a este slot" al final del body que abre el modal con `preselectedSlotId = slot.id`.

7. **`articles_first_layout.dart`** — `ListView.builder` sobre `response.articles`. Cada artículo es un `Card` con header (sku · descripción) y body con `preloaded_slots.map((p) => EntryRow(...))` + entries `isUnexpected` para este artículo. Botón "Añadir slot a este artículo" con `preselectedArticleId = article.id`.

8. **`pairs_layout.dart`** — Dos secciones en `Column`:
   - Lista compacta de slots de la tarea (`Wrap` de `Chip`s o `ListView` horizontal).
   - Lista compacta de artículos de la tarea.
   - Sección "Hallazgos registrados" con las entries actuales (cards `slot.code → sku · qty`).
   - Botón principal "Registrar hallazgo" que abre el modal con dropdowns en lugar de pickers (los slots/artículos están en memoria), permite cantidad y notas.

9. **Refactor de `sga_inventory_work_order.dart`** —
   - Eliminar `_CountEntry`, `_ListRow`, `_displayRows`, `_entries`.
   - Instanciar `InventoryEntriesController` en `initState()` y proveerlo vía `ChangeNotifierProvider.value` envolviendo el `Scaffold.body`.
   - Cambiar parseo de `_loadWorkOrder()` para construir `WorkOrderResponse` y llamar `_controller.hydrateFromResponse(response)`.
   - Cambiar `build()` para hacer `switch (_response.layout)` y devolver `SlotsFirstLayout`, `ArticlesFirstLayout` o `PairsLayout`.
   - Añadir `floatingActionButton: FloatingActionButton.extended(label: Text('Añadir artículo encontrado'), icon: Icon(Icons.add_location_alt_outlined), onPressed: _openUnexpectedDialog)`.
   - Adaptar `_submitAll()`: `await _controller.flushPending(); await postJsonDio('.../submit', { 'counts': [] });` + navegación.
   - `dispose()` llama `_controller.dispose()`.

10. **Pruebas manuales** — Verificar las 5 casuísticas creando tareas de prueba desde el backoffice con cada combinación (1, 1', 2, 2', 3, 3', 4, 5). Para cada una:
    - Layout esperado se renderiza.
    - Cantidad/notas se persisten con debounce ≤ 500 ms (verificar en DevTools Network).
    - "No cuento este ítem" sobre entry con `remoteId` lanza `DELETE`.
    - FAB "Añadir artículo encontrado" abre modal, los pickers buscan correctamente, al confirmar el entry aparece con chip "Encontrado".
    - Al cerrar y reabrir la tarea, el estado se rehidrata desde `my_results[]`.
    - `submit` se envía con `{ "counts": [] }` y navega a `SgaInventorySubmitResult`.

## Criterios de Aceptación

- [x] `GET /work-order` se parsea correctamente a `WorkOrderResponse` con `layout`, `slots[]`, `articles[]` y `my_results[]`.
- [x] La pantalla `SgaInventoryWorkOrder` selecciona el widget de layout según `response.layout` (`slots_first` → `SlotsFirstLayout`, `articles_first` → `ArticlesFirstLayout`, `pairs` → `PairsLayout`).
- [x] Casos 1 + 1' + 3 + 3' + 5 renderizan `SlotsFirstLayout`. Casos 2 + 2' renderizan `ArticlesFirstLayout`. Caso 4 renderiza `PairsLayout`.
- [x] En modo `informed`, las filas pre-cargadas muestran el `current_quantity` como valor inicial editable y el subtítulo "Stock actual: X".
- [x] En modo `blind`, las filas no muestran `current_quantity` ni stock teórico.
- [x] Cada cambio de cantidad o notas dispara `POST /results` con debounce ≤ 500 ms; el indicador `saving` aparece y luego desaparece dejando un check verde discreto.
- [x] El `CountEntry` actualiza su `remoteId` con el `id` devuelto por `POST /results`.
- [x] Marcar "No cuento este ítem" sobre un entry con `remoteId != null` dispara `DELETE /results/{remoteId}` y pone `remoteId = null`.
- [x] Marcar "No cuento" antes de que el primer `POST /results` haya respondido encadena el `DELETE` tras el `POST` y no deja entradas huérfanas.
- [x] El `FloatingActionButton.extended` "Añadir artículo encontrado" aparece en los 3 layouts.
- [x] El modal `AddUnexpectedItemDialog` permite buscar slot vía `GET /searchable-slots?q=` (debounce 300 ms) y artículo vía `GET /searchable-articles?q=`, ambos con `limit ≤ 50`.
- [x] Al confirmar el modal, el nuevo entry se persiste inmediatamente con `POST /results` (sin debounce) y aparece en el layout con chip "Encontrado" si `is_unexpected = true`.
- [x] En `slots_first` el botón "Añadir artículo a este slot" pre-fija el `slot_id` en el modal; en `articles_first` el botón "Añadir slot a este artículo" pre-fija el `article_id`.
- [x] Al reabrir una tarea en curso, `my_results[]` rehidrata las cantidades, notas, `remoteId` e `isUnexpected` de cada entrada previa.
- [x] Los entries con `isUnexpected = true` se muestran con un chip "Encontrado" o icono diferenciado.
- [x] El botón "Enviar conteos" llama `POST /submit { "counts": [] }` tras esperar al `flushPending()` del controlador.
- [x] Tras el submit exitoso, la navegación a `SgaInventorySubmitResult` funciona igual que en SPEC-006.
- [x] Un fallo de red en `POST /results` muestra un icono de error junto a la entrada con tooltip del mensaje; al pulsarlo reintenta.
- [x] Si el operario ya envió (`my_submitted_at != null`), no se permite editar ni añadir entries — la pantalla se muestra en modo solo lectura (consistente con SPEC-006).
- [x] No queda código de la lista plana `items[]` ni de `_CountEntry`/`_ListRow` privados en `sga_inventory_work_order.dart`.
- [x] `flutter analyze` no reporta nuevos warnings ni errores tras el refactor.

## Notas

- **Sin offline real**: este spec asume conexión continua durante la ejecución. Una cola persistente local con sync diferido (al estilo `GmaoOfflineRepository`) queda fuera de scope. Si la red se cae, las requests fallan y la app muestra el icono de error con retry manual. Si en el futuro se quiere paridad con GMAO, será un spec aparte.
- **Debounce 400 ms** es el valor por defecto recomendado por SPEC-017 backend. Si en pruebas se observa pérdida de trabajo cuando el usuario sale rápido de la pantalla, bajar a 300 ms. Si se observa saturación de requests con tecleo rápido, subir a 500 ms. El valor debe vivir como constante `kInventoryDebounceMs` en `sga_inventory_entries_controller.dart`.
- **Selección entre `pairs` y "matriz"**: SPEC-017 nota que una alternativa al layout `pairs` es una tabla `DataTable` con scroll horizontal (slots en columnas, artículos en filas, casillas editables). Se descarta de inicio por incompatibilidad con móviles pequeños; podría iterarse en futuro con feature flag.
- **`is_unexpected` lo decide el backend**: el frontend nunca calcula este flag. El controlador solo lee `is_unexpected` del response de `POST /results` y de `my_results[]`. Esto evita que el cliente pueda mentir sobre el origen de un hallazgo.
- **Pickers vs catálogo completo**: se opta por endpoints de búsqueda paginada en lugar de bajar el catálogo entero en `/work-order` porque hay tenants con miles de artículos y slots; bajar todo penalizaría el primer render.
- **`WorkOrderItem` legacy**: se conserva temporalmente el modelo plano por si algún test o utilidad fuera de la pantalla lo consume. Tras el refactor, una `grep` de uso debería confirmar que no queda; si está huérfano, eliminarlo.
- **Provider local del controlador**: `InventoryEntriesController` se instancia local a `SgaInventoryWorkOrder`, no en `main.dart`, porque el estado depende de la tarea concreta y debe liberarse al salir. No se reusa entre tareas distintas.
- **Performance**: en almacenes con 500+ slots, envolver cada `EntryRow` en `Selector` para evitar reconstrucción global del `ListView` al cambiar una sola cantidad. Si tras pruebas se observa lag, considerar `AutomaticKeepAliveClientMixin` en cada fila.
- **Conectividad como guard**: el FAB debe deshabilitarse si `ConnectivityProvider.isOnline == false`, mostrando un `Tooltip` "Sin conexión — restaura la red para añadir hallazgos". Las entradas con `saveError` por desconexión también deben mostrar un mensaje claro.
- **Coordinación con backend**: el deploy de esta versión Flutter requiere que SPEC-017 backend esté activo en el tenant correspondiente. Antes del release, confirmar con backend que las migraciones `2026_05_21_000001` y `2026_05_21_000002` están aplicadas en todos los tenants destino.
- **Tests unitarios**: aplicar la skill `unit-test` a `sga_inventory_entries_controller.dart` (lógica de debounce + persistencia + hidratación es testeable sin UI) y a las `fromJson` factories de los nuevos modelos. Los widgets de layout pueden tener golden tests si el equipo decide invertir en ellos, pero quedan fuera del scope mínimo.
