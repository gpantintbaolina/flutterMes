---
id: SPEC-006
title: SGA Inventory Tasks — módulo de ejecución de inventario en Flutter
created_at: 2026-05-20T00:00:00
status: done
---

# SPEC-006: SGA Inventory Tasks — módulo de ejecución de inventario en Flutter

## Descripción

Implementar el módulo de ejecución de inventario en Flutter. El punto de entrada es `lib/pages/sga_inventory_tasks.dart`, que actualmente es una copia del módulo GMAO de órdenes de trabajo y debe transformarse completamente en el listado de tareas de inventario del operario.

El flujo completo cubre tres pantallas:

1. **Mis tareas** (`sga_inventory_tasks.dart`) — lista de tareas asignadas al operario, con badge de estado y bloqueo si ya envió sus conteos.
2. **Orden de trabajo** (`sga_inventory_work_order.dart`) — detalle de los ítems a contar, agrupados por slot, con campos de cantidad y notas por ítem.
3. **Resultado del envío** (`sga_inventory_submit_result.dart`) — confirmación tras el envío, mostrando progreso grupal o pantalla de tarea completada.

El backend ya implementó los 5 endpoints (SPEC-016 backend):
- `GET /v1/sga/inventory-tasks/my-tasks`
- `GET /v1/sga/inventory-tasks/{id}/work-order`
- `POST /v1/sga/inventory-tasks/{id}/start`
- `POST /v1/sga/inventory-tasks/{id}/submit`
- `GET /v1/sga/inventory-tasks/{id}/progress`

## Contexto y Motivación

El módulo SGA ya tiene stock list, traslados y recepción de albaranes. La ejecución de inventarios físicos es el eslabón que faltaba: permite a los operarios registrar conteos en campo y generar automáticamente una `SgaStockAdjustmentRequest` cuando todo el equipo termina (flujo de aprobación supervisor ya existente en SPEC-005 / SPEC-011 backend).

`sga_inventory_tasks.dart` fue copiado del módulo GMAO. Tiene la estructura correcta (StatefulWidget con online/offline, `MesDataTablePage`) pero toda la lógica de dominio apunta a GMAO (URL, `formatElement`, colores, navegación). Hay que reescribir esa lógica conservando el patrón de la pantalla.

## Análisis Técnico

### Estado actual de `sga_inventory_tasks.dart`

El archivo copiado usa:
- `urlGetDynamic = 'api/v1/gmao/order2/app/list'` → debe cambiar a `api/v1/sga/inventory-tasks/my-tasks`
- `formatElement` mapea campos GMAO (`gp_id`, `gp_state`, `MSDRLS07`, etc.) → debe mapear campos de inventory tasks
- `GmaoOfflineRepository` para caché offline → **no aplica** aquí; la spec no contempla offline para inventario, usar vista simple de error de conexión
- `RoutesV2().gmaoViewTechnicalTimers` → debe navegar a la nueva `SgaInventoryWorkOrder`
- Filtros "En proceso / Todos" → reemplazar por filtros de estado `pending,in_progress` / `completed`
- Colores de estado GMAO → nuevo mapa de colores de inventario

### Modelos de datos a crear

Crear `lib/interfaces_backend/sga_inventory_task.dart`:

```dart
class InventoryTaskSummary {
  final int id;
  final int warehouseId;
  final String warehouseName;
  final String mode;           // 'blind' | 'informed'
  final String status;         // 'pending' | 'in_progress' | 'completed'
  final String? slotScope;     // 'all' | 'specific'
  final String? articleScope;  // 'all' | 'specific'
  final DateTime? scheduledAt;
  final String? notes;
  final int slotsCount;
  final int articlesCount;
  final DateTime? mySubmittedAt;
}

class WorkOrderTask {
  final int id;
  final String mode;
  final String slotScope;
  final String articleScope;
  final String status;
  final String? notes;
  final int warehouseId;
  final String warehouseName;
  final DateTime? mySubmittedAt;
}

class WorkOrderItem {
  final int slotId;
  final String slotCode;
  final String? slotDenominacion;
  final String? dependency;
  final int articleId;
  final String skuCode;
  final String shortDesc;
  final double? currentQuantity; // null si mode=blind
}

class CountEntry {
  final int slotId;
  final int articleId;
  double quantity;
  String? notes;
  bool included; // false = "no cuento este ítem"
}

class InventoryProgress {
  final int totalAssigned;
  final int totalSubmitted;
  final List<SubmittedUser> submittedUsers;
  final List<PendingUser> pendingUsers;
}
```

### Patrones del proyecto a reutilizar

| Patrón | Dónde existe | Cómo aplicar |
|---|---|---|
| `GetHttpClientCustom.getDio()` / `postDio()` | `lib/services/httpClient.dart` | Todas las llamadas HTTP de este módulo |
| `BaseAppBar` con `goBackBool: true` | `lib/components/app_bar.dart` | AppBar de work order y submit result |
| `ScaffoldGetAssetsComponent` | patrón general | NO usar aquí; las 3 pantallas usan `Scaffold` directamente como `_OfflineOperationsList` |
| `ColorsCards` | `lib/interfaces_frontend/colors_cards.dart` | Colorear filas en "Mis tareas" según estado |
| `MesDataTablePage` | `lib/pages/mes_data_table_page.dart` | Pantalla "Mis tareas" (online) |
| `snackBarFinalError` / `snackBarFinalSuccessful` | `lib/final/snack_bar.dart` | Feedback en submit |
| `Consumer<ConnectivityProvider>` | provider pattern | Guard de conectividad en work order |
| `RoutesV2` | `lib/config/routes.dart` | Añadir métodos de navegación aquí |

### Lógica de negocio en Flutter

**Pantalla "Mis tareas" — lógica de filtros:**
- Labels: `['Activas', 'Completadas']`
- "Activas" → query param `status=pending,in_progress`
- "Completadas" → query param `status=completed`
- `formatElement` mapea la respuesta del endpoint a las claves que `MesDataTablePage` espera

**Formato de elemento para `MesDataTablePage`:**
```dart
Map formatElement(dynamic element) {
  return {
    'gp_id': element['id'] ?? '',
    'Estado': element['status'] ?? '',
    'Almacén': element['warehouse']?['name'] ?? '',
    'Modo': element['mode'] == 'blind' ? 'Ciego' : 'Informado',
    'Fecha programada': element['scheduled_at'] ?? '',
    'Slots': element['slots_count']?.toString() ?? '0',
    'Artículos': element['articles_count']?.toString() ?? '0',
    'Enviado': element['my_submitted_at'] != null ? 'Sí' : 'No',
    '_my_submitted_at': element['my_submitted_at'],
  };
}
```

**Colores de estado:**
```dart
const statusColors = {
  'pending': Colors.orange,
  'in_progress': Theme.of(context).colorScheme.primary,
  'completed': Colors.green,
};
```

**Bloqueo de tap si ya envió:**
Si `element['_my_submitted_at'] != null`, mostrar `SnackBar('Ya enviaste tus conteos para esta tarea.')` y no navegar.

**Pantalla "Orden de trabajo" — flujo al entrar:**
1. Al montar la pantalla → `POST /{id}/start` (idempotente, ignorar error si ya está `in_progress`).
2. `GET /{id}/work-order` → cargar ítems.
3. Agrupar ítems por `slotId` con `Map<int, List<WorkOrderItem>>`.
4. Construir lista `List<CountEntry>` con `included = true` por defecto.

**Modo blind vs. informed:**
- `blind`: `TextFormField` vacío, sin hint de cantidad actual.
- `informed`: `TextFormField` con `initialValue` = `currentQuantity.toString()`, subtítulo "Stock actual: X".

**Botón "No cuento este ítem":** toggle `CountEntry.included = false`, oculta/tacha el campo de cantidad.

**Envío:**
```dart
final counts = entries
    .where((e) => e.included)
    .map((e) => {'slot_id': e.slotId, 'article_id': e.articleId, 'quantity': e.quantity, if (e.notes != null) 'notes': e.notes})
    .toList();
// counts puede ser [] — válido según API
await _submit(taskId, counts);
```

**Pantalla "Resultado del envío":**
- Si `task_completed == true` → mostrar confirmación final con `adjustment_request_id`.
- Si `task_completed == false` → mostrar progreso grupal con botón de refresh manual (`GET /{id}/progress`).

### Registro del módulo

- `lib/config/modules_actives.dart`: añadir entrada para la clave del módulo SGA inventory tasks (a confirmar con el tenant — posiblemente `'sga_inventory_tasks'`).
- `lib/config/routes.dart`: añadir `sgaInventoryWorkOrder({required int id, required BuildContext context})` y `sgaInventorySubmitResult(...)`.

## Plan de Implementación

### Archivos a crear
- `lib/pages/sga_inventory_work_order.dart` — Pantalla de orden de trabajo + formulario de conteo
- `lib/pages/sga_inventory_submit_result.dart` — Pantalla post-envío (progreso grupal / tarea completada)
- `lib/interfaces_backend/sga_inventory_task.dart` — Modelos de datos del dominio

### Archivos a modificar
- `lib/pages/sga_inventory_tasks.dart` — Reemplazar toda la lógica GMAO por lógica de inventory tasks (URL, `formatElement`, colores, navegación, filtros, eliminación de dependencias offline de GMAO)
- `lib/config/routes.dart` — Añadir `sgaInventoryWorkOrder` y `sgaInventorySubmitResult`
- `lib/config/modules_actives.dart` — Registrar la entrada del módulo si no existe

### Pasos ordenados

1. **Modelos** — Crear `lib/interfaces_backend/sga_inventory_task.dart` con los 5 modelos (`InventoryTaskSummary`, `WorkOrderTask`, `WorkOrderItem`, `CountEntry`, `InventoryProgress` y sus sub-modelos). Usar `fromJson` factories.

2. **Rutas** — En `lib/config/routes.dart`, añadir:
   ```dart
   Future<void> sgaInventoryWorkOrder({required int taskId, required BuildContext context}) async {
     await Navigator.push(context, CupertinoPageRoute(builder: (_) => SgaInventoryWorkOrder(taskId: taskId)));
   }
   Future<void> sgaInventorySubmitResult({required int taskId, required Map<String, dynamic> submitResponse, required BuildContext context}) async {
     await Navigator.push(context, CupertinoPageRoute(builder: (_) => SgaInventorySubmitResult(taskId: taskId, submitResponse: submitResponse)));
   }
   ```

3. **Refactor `sga_inventory_tasks.dart`** — Cambiar:
   - Eliminar imports de `GmaoOfflineRepository`, `MesDataTableToolsProvider` si no se usan
   - `urlGetDynamic` inicial → `'api/v1/sga/inventory-tasks/my-tasks'`
   - Labels → `['Activas', 'Completadas']`
   - `formatElement` → nuevo mapping
   - `ColorsCards` key → `'Estado'` con colores por `status`
   - `onClick` → validar `_my_submitted_at`, luego navegar con `RoutesV2().sgaInventoryWorkOrder`
   - Bloque offline → reemplazar `_OfflineOperationsList` con GMAO por un `Scaffold` simple que muestre "Sin conexión — no disponible en modo offline" (inventario no tiene caché)
   - Parámetro URL dinámico al cambiar filtro: `'api/v1/sga/inventory-tasks/my-tasks?status=pending,in_progress'` vs `'?status=completed'` (verificar cómo `MesDataTablePage` maneja query params — si no los soporta en URL, usar `simpleFilter` o ajustar)

4. **`sga_inventory_work_order.dart`** — StatefulWidget con:
   - Parámetro: `final int taskId`
   - `initState`: llama `_start()` y `_loadWorkOrder()`
   - `_start()`: `POST /{taskId}/start`, ignorar 422 si ya `in_progress`
   - `_loadWorkOrder()`: `GET /{taskId}/work-order`, parsear a `WorkOrderTask` + `List<WorkOrderItem>`, construir `List<CountEntry>`
   - `_groupBySlot()`: `Map<int, List<int>>` (índices en `_entries`) agrupados por `slotId`
   - `build`: `Scaffold` con `BaseAppBar`, `ListView` de grupos de slots, cada ítem con `TextFormField(keyboardType: TextInputType.numberWithOptions(decimal: true))`, toggle "No cuento este ítem", campo de notas expandible
   - `_submitAll()`: construir body, llamar `POST /{taskId}/submit`, navegar a `SgaInventorySubmitResult`

5. **`sga_inventory_submit_result.dart`** — StatelessWidget/StatefulWidget con:
   - Parámetros: `int taskId`, `Map<String, dynamic> submitResponse`
   - Si `task_completed == true`: pantalla de éxito con icono verde, texto "Tarea completada", referencia al `adjustment_request_id`
   - Si `task_completed == false`: mostrar `progress.submitted` / `progress.total`, lista de usuarios pendientes (desde `submitResponse['progress']`), botón "Actualizar" que llama `GET /{taskId}/progress` y recarga el widget
   - AppBar con `goBackBool: true`

6. **Registro del módulo** — Añadir en `modules_actives.dart` si la clave del módulo está definida. Si no se conoce la clave exacta, dejar comentado con `// TODO: confirmar key con backend`.

## Criterios de Aceptación

- [x] "Mis tareas" muestra las tareas asignadas al operario autenticado con badge de estado (naranja/azul/verde).
- [x] El filtro "Activas" llama al endpoint con `status=pending,in_progress`; "Completadas" con `status=completed`.
- [x] Tap en tarea con `mySubmittedAt != null` muestra SnackBar "Ya enviaste" y no navega.
- [x] Tap en tarea sin `mySubmittedAt` navega a la pantalla de orden de trabajo.
- [x] Al entrar a la orden de trabajo, se llama `POST /start` automáticamente.
- [x] Los ítems se muestran agrupados por slot.
- [x] Modo `blind`: campos de cantidad vacíos, sin hint de stock actual.
- [x] Modo `informed`: campos pre-rellenados con `currentQuantity` y subtítulo "Stock actual: X".
- [x] Botón "No cuento este ítem" excluye el ítem del array `counts` al enviar.
- [x] Envío con `counts: []` (todos excluidos) es aceptado y navega al resultado.
- [x] Pantalla de resultado con `task_completed: false` muestra progreso grupal y botón de actualizar.
- [x] Pantalla de resultado con `task_completed: true` muestra confirmación con `adjustment_request_id`.
- [x] Sin conexión: "Mis tareas" muestra mensaje "Sin conexión — accede cuando tengas red" en lugar de la lista GMAO offline.
- [x] No hay imports ni dependencias de `GmaoOfflineRepository` en las páginas de inventario.

## Notas

- **Sin offline**: A diferencia del módulo GMAO, el inventario no tiene caché offline en este spec. Si el usuario no tiene conexión al entrar a "Mis tareas", mostrar un `Center` con texto explicativo. No usar `GmaoOfflineRepository`.
- **Query params en `MesDataTablePage`**: Verificar si `MesDataTablePage` soporta query params en `urlGet` o si los pasa por separado. Si no los soporta, gestionar los filtros de status con el parámetro `simpleFilter` o construir la URL completa con `?status=...` directamente en `urlGetDynamic`.
- **Teclado numérico decimal**: Los campos de cantidad deben permitir decimales (`TextInputType.numberWithOptions(decimal: true)`) porque `counted_quantity` es `DECIMAL(10,2)`.
- **Scroll en almacenes grandes**: La work order puede tener cientos de ítems. Usar `ListView.builder` (no `Column`) en la vista agrupada por slots para garantizar rendimiento.
- **Validación de cantidad**: La API requiere `quantity >= 0`. Validar antes de enviar; no permitir valores negativos ni texto no numérico.
- **Clave de módulo**: La clave exacta del módulo en `modules_actives.dart` debe coordinarse con el equipo backend/frontend para que el dashboard la muestre correctamente.
- **`uid` en headers**: El interceptor HTTP ya inyecta `uid` automáticamente; el valor será `sgav2_inventory_tasks` según SPEC-016 backend. No necesita acción adicional en Flutter.
