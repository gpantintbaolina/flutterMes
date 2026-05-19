---
id: SPEC-005
title: Traslado de artículo desde Stock List
created_at: 2026-05-19T12:10:46
status: done
---

# SPEC-005: Traslado de artículo desde Stock List

## Descripción

En la página `SgaStockList` (`lib/pages/sga_stock_list.dart`), que muestra un listado paginado de stock por slot, se requiere que al pulsar sobre una fila aparezca un `BottomSheet` (con `SafeArea` como widget raíz) que permita al usuario:

1. Seleccionar la **cantidad** a trasladar (por defecto la cantidad total disponible en ese stock).
2. Seleccionar la **ubicación destino** (slot libre del mismo almacén) mediante un buscador de slots.
3. Confirmar el traslado, que ejecuta la misma llamada API que usa el flujo interno de `SgaLocationUnifiedForm`.

El bottom sheet se cierra automáticamente tras un traslado exitoso y se muestra un `SnackBar` de confirmación.

## Contexto y Motivación

En `SgaLocationUnifiedForm` ya existe toda la lógica de traslado interno:

- **`_SlotsPickerSheet`** (línea 1893): bottom sheet que llama a `api/v1/sga/location/slots/free` y permite elegir el slot destino.
- **`_handleSubmitInternal()`** (línea 214): POST a `api/v1/sga/location/slots/{originSlot}/stock/transfer` con `{article_id, quantity, to_slot_id}`.

El flujo en `SgaLocationUnifiedForm` exige pasar por 3 pasos (seleccionar almacén → seleccionar artículos → guardar), lo que es engorroso cuando el usuario ya está viendo el listado de stock. La nueva funcionalidad ofrece un acceso directo de un solo toque desde `SgaStockList`.

Pertenece al módulo **SGA** (gestión de almacén).

## Análisis Técnico

### Datos disponibles por fila en `SgaStockList`

El formato que expone `SgaStockListLogic.formatElement()` extrae los campos visibles, pero el callback `onClick` recibe el elemento crudo de la API. De ese elemento se pueden leer:

| Campo necesario | Ruta en el elemento crudo |
|---|---|
| `warehouse_id` | `element['slot']['warehouse']['id']` |
| `origin_slot_id` | `element['slot_id']` o `element['slot']['id']` |
| `article_id` | `element['article_id']` o `element['article']['id']` |
| `quantity` disponible | `element['quantity']` |
| Nombre artículo (display) | `element['article']['short_desc']` |
| Código slot origen (display) | `element['slot']['code']` |

### Endpoint de traslado

```
POST api/v1/sga/location/slots/{originSlotId}/stock/transfer
Body (FormData):
  article_id: <int>
  quantity:   <double>
  to_slot_id: <int>
```

Idéntico al usado en `_handleSubmitInternal` (línea 223 de `sga_location_unified_form.dart`).

### Endpoint de slots libres (picker)

```
GET api/v1/sga/location/slots/free?paginate=15&warehouse_id={warehouseId}&search={q}
```

Idéntico al usado en `_SlotsPickerSheet` (línea 1924 de `sga_location_unified_form.dart`).

### Componentes a reutilizar / extraer

- La lógica de `_SlotsPickerSheet` está actualmente como clase privada (`_`) dentro de `sga_location_unified_form.dart`. Para compartirla con `SgaStockList` sin duplicación, se extraerá a un componente público: `lib/components/sga_slots_picker_sheet.dart`.
- Se creará un segundo sheet de nivel superior: `lib/components/sga_stock_transfer_sheet.dart`, que orquesta la selección de cantidad y llama al slot picker, ejecutando el traslado.
- `SgaLocationUnifiedForm` reemplazará su uso de `_SlotsPickerSheet` privada por la nueva clase pública, eliminando duplicación.

### Flujo UX del nuevo bottom sheet

```
onClick(element)
  └─> showModalBottomSheet ─> SgaStockTransferSheet(
        warehouseId, originSlotId, articleId, availableQty, articleName, slotCode
      )
        ├─ SafeArea
        │   ├─ Cabecera: nombre artículo + slot origen
        │   ├─ Campo "Cantidad" (numérico, default = availableQty, max = availableQty)
        │   └─ Botón "Seleccionar ubicación destino"
        │       └─> showModalBottomSheet ─> SgaSlotsPickerSheet(warehouseId, excludeSlotId: originSlotId)
        │               └─ Al seleccionar slot → cierra picker, ejecuta POST transfer
        │                   ├─ Éxito: cierra transfer sheet + SnackBar verde
        │                   └─ Error: SnackBar rojo (errorMessage(e))
        └─ Botón "Cancelar"
```

### Archivos afectados

| Archivo | Acción |
|---|---|
| `lib/components/sga_slots_picker_sheet.dart` | **Crear** — clase pública extraída de `_SlotsPickerSheet` |
| `lib/components/sga_stock_transfer_sheet.dart` | **Crear** — sheet de traslado con cantidad + llamada al picker |
| `lib/pages/sga_stock_list.dart` | **Modificar** — implementar `onClick` |
| `lib/pages/sga_location_unified_form.dart` | **Modificar** — sustituir `_SlotsPickerSheet` privada por la pública |

## Plan de Implementación

### Archivos a crear

- `lib/components/sga_slots_picker_sheet.dart` — Widget `SgaSlotsPickerSheet` con parámetros `warehouseId` y `excludeSlotId`. Extracción directa de `_SlotsPickerSheet` haciéndola pública.
- `lib/components/sga_stock_transfer_sheet.dart` — Widget `SgaStockTransferSheet` con parámetros `warehouseId`, `originSlotId`, `articleId`, `availableQty` (num), `articleName` (String), `slotCode` (String). Orquesta la UX y hace el POST.

### Archivos a modificar

- `lib/pages/sga_location_unified_form.dart` — Eliminar clase privada `_SlotsPickerSheet` y sustituir sus usos por `SgaSlotsPickerSheet` importado desde components.
- `lib/pages/sga_stock_list.dart` — Implementar el callback `onClick` con `showModalBottomSheet` que abre `SgaStockTransferSheet`.

### Pasos ordenados

1. **Crear `sga_slots_picker_sheet.dart`**: copiar el cuerpo de `_SlotsPickerSheet` (líneas 1893–2100 del form), renombrarlo a `SgaSlotsPickerSheet`, hacerlo público, añadir import de `GetHttpClientCustom` y `SgaLocationUnifiedLogic`.

2. **Crear `sga_stock_transfer_sheet.dart`**: implementar el sheet con:
   - `SafeArea` como root.
   - Cabecera con nombre del artículo y slot origen.
   - `TextField` numérico para cantidad (default = `availableQty`, max = `availableQty`).
   - `ElevatedButton` "Seleccionar ubicación destino" que abre `SgaSlotsPickerSheet` y, al recibir el slot, ejecuta el POST de traslado.
   - Manejo de estados loading/error con `SnackBar`.
   - Al éxito: `Navigator.of(context).pop(true)`.

3. **Actualizar `sga_location_unified_form.dart`**: añadir import de `SgaSlotsPickerSheet`, eliminar la clase `_SlotsPickerSheet` privada (líneas 1893–2100), y ajustar el `showModalBottomSheet` en `_buildStep2Internal` (línea 1076) para usar `SgaSlotsPickerSheet`.

4. **Actualizar `sga_stock_list.dart`**: en el callback `onClick`, extraer `warehouseId`, `originSlotId`, `articleId`, `availableQty`, `articleName`, `slotCode` del elemento crudo. Abrir `SgaStockTransferSheet` con `showModalBottomSheet(isScrollControlled: true)`. Si el result es `true`, llamar a `setState(() => reloder = !reloder)` para refrescar la tabla.

## Criterios de Aceptación

- [x] Al pulsar una fila en `SgaStockList`, aparece un bottom sheet desde abajo.
- [x] El bottom sheet tiene `SafeArea` como widget raíz.
- [x] El sheet muestra el nombre del artículo y el slot de origen.
- [x] El campo de cantidad está pre-rellenado con la cantidad disponible y no permite superar ese valor.
- [x] Al pulsar "Seleccionar ubicación destino" se muestra el picker de slots libres del mismo almacén.
- [x] El slot de origen está excluido del picker de destino.
- [x] Al seleccionar un slot destino se ejecuta el POST de traslado sin pasos adicionales.
- [x] Un `SnackBar` verde confirma el éxito del traslado.
- [x] Un `SnackBar` rojo muestra el error si el API falla.
- [x] Tras el traslado exitoso, la tabla se refresca automáticamente.
- [x] `SgaLocationUnifiedForm` sigue funcionando correctamente usando el slot picker extraído.
- [x] No hay código duplicado: `_SlotsPickerSheet` privada eliminada del form.

## Notas

- `SgaStockList` usa `MesDataTablePage`, que proporciona el elemento crudo en `onClick`. La firma actual es `onClick: (element) async {}`. La variable `reloder` (typo existente, no corregir para no romper el build) se usa para forzar reload de la tabla al cambiar su valor con `setState`.
- El endpoint de slots libres devuelve paginación; el picker carga los primeros 15 resultados y permite buscar. No se requiere paginación adicional en el picker (consistente con la implementación actual en el form).
- No se debe modificar la firma de `MesDataTablePage` ni de `SgaStockListLogic.formatElement`.
- La extracción de `_SlotsPickerSheet` a componente público es una mejora de arquitectura que el usuario pidió implícitamente al reutilizar la misma lógica; mantenerla privada forzaría duplicación.
