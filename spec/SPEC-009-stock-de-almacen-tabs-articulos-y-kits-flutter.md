---
id: SPEC-009
title: Stock de almacén — tabs Artículos y Kits (Flutter)
created_at: 2026-05-25T00:00:00
status: done
---

# SPEC-009: Stock de almacén — tabs Artículos y Kits (Flutter)

## Descripción

Convertir la pantalla `SgaStockList` (actualmente un listado único de artículos en stock) en una vista con dos pestañas:

- **Tab "Artículos"** — el listado actual sin cambios funcionales (traslado, reincorporación a stock, reenvío a proveedores).
- **Tab "Kits"** — nuevo listado de stock de kits (`api/v1/sga/kits/stock/list`) con cuatro acciones por fila (consumir, extraer artículo, reparar, desintegrar) y un botón global de ensamblado en el AppBar.

## Contexto y Motivación

Módulo: **SGA** — Stock y almacén.

El backoffice ya dispone de una vista de stock de almacén con dos tabs (Artículos / Kits) en `backoffice/components/sga2/SgaWarehousesStockList.vue`. La app móvil solo expone el tab de artículos. Con el módulo de kits activo (SPEC-025), los operadores de almacén necesitan gestionar kits ensamblados directamente desde el dispositivo: ver stock, consumirlos, extraer componentes, repararlos, desintegrarlos y ensamblar nuevos.

## Análisis Técnico

### Patrón de tabs en Flutter

`SgaStockList` añade `SingleTickerProviderStateMixin` a su `State`, crea un `TabController(length: 2)` en `initState` y lo dispone en `dispose`. El `build` devuelve un `Scaffold` con:

```
AppBar (BaseAppBar)
  bottom: TabBar(['Artículos', 'Kits'])
  actions: [if (_tab.index == 1) IconButton(ensamblar)]
body: TabBarView
  [0] _ArticulosTab
  [1] _KitsTab (importado de sga_kit_stock_tab.dart)
```

Para que el botón "Ensamblar" aparezca/desaparezca reactivamente, el `State` hace `_tabController.addListener(() { setState(() {}); })` en `initState`.

### MesDataTablePage ya soporta baseApp

`MesDataTablePage` (`lib/pages/mes_data_table_page.dart:40`) ya tiene el parámetro `baseApp: bool?`. Cuando se pasa `baseApp: true`, el widget omite su Scaffold interno y devuelve solo el contenido, apto para incrustarse en el `TabBarView` sin anidar Scaffolds.

### SgaSlotPickerSheet ya existe

`SgaStockTransferSheet` importa `sga_slots_picker_sheet.dart`. Los bottom sheets de kits que necesitan selección de slot reutilizan directamente `SgaSlotPickerSheet` con el parámetro `fetchingSlots` correspondiente.

### Extracción de _ArticulosTab

El `format` callback actual cierra sobre `reloder`, `setState`, `mounted` y `context`. Al extraerlo a `_ArticulosTab extends StatefulWidget`, cada variable pasa a ser miembro del propio State del widget hijo, eliminando la dependencia del padre. El reload se maneja con `bool _reload` interno al `_ArticulosTabState`.

### _KitsTab

Widget `StatefulWidget` separado en `lib/pages/sga_kit_stock_tab.dart`. Tiene su propio `bool _reload`. Su `format` callback:

```dart
Map _formatKit(dynamic element) {
  final Map raw = element is Map ? element : {};
  final kit     = (raw['kit']  as Map?) ?? {};
  final slot    = (raw['slot'] as Map?) ?? {};
  final bool incomplete = raw['is_incomplete'] == true;
  final bool allowPartial = kit['allow_partial_disintegration'] == true;
  final kitStockId = raw['id'];
  final kitName    = kit['name']?.toString() ?? '—';
  final slotId     = raw['slot_id'];
  final warehouseId = (slot['warehouse_id']);

  final formatted = <String, dynamic>{
    '#all'    : raw,
    'Kit'     : kitName,
    'SKU'     : kit['sku_code']?.toString() ?? '—',
    'Uds.'    : raw['quantity']?.toString() ?? '—',
    'Slot'    : slot['code']?.toString() ?? '—',
    'Almacén' : (slot['warehouse'] as Map?)?['name']?.toString() ?? '—',
    'Estado'  : incomplete ? 'Incompleto' : 'Completo',
  };

  final buttons = <Widget>[];
  if (!incomplete) buttons.add(_consumeButton(kitStockId, kitName, raw['quantity']));
  if (allowPartial) buttons.add(_extractButton(raw));
  if (incomplete)  buttons.add(_repairButton(kitStockId, kitName));
  buttons.add(_disintegrateButton(kitStockId, kitName, slotId, warehouseId));

  formatted['Acciones'] = Wrap(spacing: 6, children: buttons);
  return formatted;
}
```

Los métodos `_consumeButton`, `_extractButton`, `_repairButton`, `_disintegrateButton` abren bottom sheets y llaman `setState(() => _reload = !_reload)` si el sheet devuelve `true`.

### Botón "Ensamblar" en AppBar

Visible solo cuando `_tabController.index == 1`. Al pulsarlo:
1. Busca kits disponibles: `GET api/v1/sga/kits/list?paginate=9999` (autocomplete/dropdown).
2. Al seleccionar un kit, abre `SgaKitAssembleSheet`.
3. Si devuelve `true`, notifica al `_KitsTab` mediante un callback `onAssembled` que el padre pasa al hijo para disparar su reload interno.

Alternativa más simple: el `_KitsTab` expone un `GlobalKey<_KitsTabState>` accesible desde el padre para llamar `reload()`. Se prefiere el callback para no exponer el State.

### Endpoints y payloads

| Acción | Método | URL | Body |
|--------|--------|-----|------|
| Listar | GET | `api/v1/sga/kits/stock/list` | — |
| Consumir | POST | `api/v1/sga/kits/stock/consume` | `{ kit_stock_id, quantity }` |
| Extraer | POST | `api/v1/sga/kits/stock/extract` | `{ kit_stock_id, article_id, quantity, dest_slot_id }` |
| Reparar | POST | `api/v1/sga/kits/stock/repair` | `{ kit_stock_id }` |
| Desintegrar | POST | `api/v1/sga/kits/stock/disintegrate` | `{ kit_stock_id, dest_slot_id }` |
| Ensamblar | POST | `api/v1/sga/kits/stock/assemble` | `{ kit_id, source_slot_id, dest_slot_id, quantity }` |

### Bottom sheets — firma y patrón común

Todos son `StatefulWidget` que se abren con `showModalBottomSheet<bool>(isScrollControlled: true, ...)` y devuelven `Navigator.pop(context, true)` en éxito. Usan `GetHttpClientCustom().postDio(...)` y muestran errores con `snackBarFinalError`. El mixin de `_loading` sigue el patrón de `SgaStockTransferSheet`.

**SgaKitConsumeSheet** — inputs: `kitStockId`, `kitName`, `availableQty (num)`. Campo numérico con `TextInputFormatter` numérico. Validación: `0 < qty ≤ availableQty`.

**SgaKitExtractSheet** — inputs: objeto `kitStock` completo (`raw`). Extrae `kit['items']` para mostrar un `SelectComponent` de artículos de la receta. Campo numérico de cantidad. `SgaSlotPickerSheet` para destino. URL slots destino: `api/v1/sga/location/slots/free?paginate=15&warehouse_id=$warehouseId`.

**SgaKitRepairSheet** — inputs: `kitStockId`, `kitName`. Pantalla confirmación simple (sin inputs extra). POST directo. Opcionalmente puede mostrar una lista de componentes faltantes si el endpoint los devuelve en el objeto `raw`.

**SgaKitDisintegrateSheet** — inputs: `kitStockId`, `kitName`, `slotId`, `warehouseId`. `SgaSlotPickerSheet` para seleccionar slot destino de los componentes. URL: `api/v1/sga/location/slots/free?paginate=15&warehouse_id=$warehouseId`.

**SgaKitAssembleSheet** — inputs: objeto `kit` (id, name, items). Dos `SgaSlotPickerSheet`: slot origen (artículos de los componentes) y slot destino (donde irá el kit). Campo cantidad. URL slots: `api/v1/sga/location/slots/free?paginate=15`.

## Plan de Implementación

### Archivos a crear

- `lib/pages/sga_kit_stock_tab.dart` — `_KitsTab` (StatefulWidget) con `MesDataTablePage(baseApp: true)`, `_formatKit`, botones de acción y callback `onAssembled`
- `lib/components/sga_kit_consume_sheet.dart` — bottom sheet de consumo de kit
- `lib/components/sga_kit_extract_sheet.dart` — bottom sheet de extracción de artículo de kit
- `lib/components/sga_kit_repair_sheet.dart` — bottom sheet de reparación de kit incompleto
- `lib/components/sga_kit_disintegrate_sheet.dart` — bottom sheet de desintegración de kit
- `lib/components/sga_kit_assemble_sheet.dart` — bottom sheet de ensamblado de kit nuevo

### Archivos a modificar

- `lib/pages/sga_stock_list.dart` — añadir `SingleTickerProviderStateMixin`, `TabController`, convertir `build` a `Scaffold` con `TabBar`; extraer lógica actual a `_ArticulosTab` (clase interna o en archivo propio)

### Pasos ordenados

1. Refactorizar `sga_stock_list.dart`: añadir mixin + `TabController`, extraer `_ArticulosTab` con `MesDataTablePage(baseApp: true, ...)` y toda la lógica actual. Verificar tab Artículos sin regresiones.
2. Añadir el `TabBar` en el AppBar y el `TabBarView` con `_ArticulosTab` en índice 0 y un placeholder en índice 1. Confirmar navegación entre tabs.
3. Crear `sga_kit_stock_tab.dart` con `_KitsTab` y `_formatKit` básico (sin acciones). Reemplazar el placeholder del paso 2.
4. Añadir el `IconButton` de ensamblar en el AppBar del padre, visible solo cuando `_tabController.index == 1`. Implementar picker de kit con autocomplete (GET kits/list).
5. Crear `SgaKitAssembleSheet` e integrarlo con el picker del paso 4.
6. Crear `SgaKitConsumeSheet` e integrarlo en `_formatKit` (botón "Consumir", solo si `!incomplete`).
7. Crear `SgaKitDisintegrateSheet` e integrarlo (botón "Desintegrar", siempre).
8. Crear `SgaKitExtractSheet` con selector de artículo de la receta + `SgaSlotPickerSheet` destino. Integrar (solo si `allow_partial_disintegration`).
9. Crear `SgaKitRepairSheet` e integrarlo (botón "Reparar", solo si `incomplete`).
10. Verificar recarga del listado tras cada operación exitosa (sheet devuelve `true` → `setState(() => _reload = !_reload)`).

## Criterios de Aceptación

- [x] La pantalla de stock muestra dos pestañas: "Artículos" y "Kits".
- [x] El tab "Artículos" funciona exactamente igual que antes (traslado, reincorporación, reenvío a proveedor).
- [x] El tab "Kits" lista el stock de kits con nombre, SKU, unidades, slot, almacén y estado.
- [x] Las filas incompletas muestran "Incompleto" en la columna Estado.
- [x] El botón "Consumir" solo aparece para kits con `is_incomplete = false`.
- [x] El botón "Extraer artículo" solo aparece si `kit.allow_partial_disintegration = true`.
- [x] El botón "Reparar" solo aparece para kits con `is_incomplete = true`.
- [x] El botón "Desintegrar" aparece siempre.
- [x] El botón "Ensamblar kit" del AppBar solo es visible en el tab Kits.
- [x] Tras cualquier operación exitosa (consume, extract, repair, disintegrate, assemble), el listado de kits se recarga automáticamente.
- [x] Los bottom sheets validan los inputs antes de enviar (cantidad > 0, slot seleccionado cuando aplica).
- [x] Los errores de API se muestran con `SnackBar` de error usando `snackBarFinalError`.
- [x] No hay regresión en el tab de Artículos.

## Notas

- `MesDataTablePage.baseApp` ya existe en el widget (`lib/pages/mes_data_table_page.dart:40`) — no necesita modificarse.
- El selector de slot en los bottom sheets reutiliza `SgaSlotPickerSheet` ya importado en `SgaStockTransferSheet`. URI de slots libres: `api/v1/sga/location/slots/free?paginate=15&warehouse_id=$warehouseId`.
- La primera versión del tab Kits no filtra por `warehouse_id` al listar (se puede añadir como mejora futura con el mismo patrón de filtros extra `moreFilters` de `MesDataTablePage`).
- Dependencia: SPEC-025 (módulo de kits backend). Los endpoints deben estar disponibles en preprod antes de integrar los bottom sheets.
- Referencia backoffice: `backoffice/components/sga2/SgaWarehousesStockList.vue` tab Kits para la lógica de visibilidad de botones.
