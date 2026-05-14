---
id: SPEC-003
title: Página Recepciones de Albarán (sgav2_albaran_receptions)
created_at: 2026-05-13T11:28:00
status: done
---

# SPEC-003: Página Recepciones de Albarán (sgav2_albaran_receptions)

## Descripción

Crear una nueva página de listado de **Recepciones de Albarán** en la app Flutter, accesible mediante la clave de módulo `sgav2_albaran_receptions` que llega desde el backend. La pantalla muestra el historial completo de recepciones (incluyendo las procesadas), y al pulsar una fila abre un **panel de detalle** (modal bottom sheet o dialog) con la información completa del albarán y sus líneas, sin necesidad de navegar a una pantalla nueva.

La referencia visual es el backoffice web en:
`https://lipasam.tenant.preprod-dynamic.getassets-e.com/home/gestion_de_inventario/sga2/albaran-receptions`

Credenciales de inspección: `lipasam@tobalina.com` / `M53qdwqx69457ef06b363`

---

## Contexto y Motivación

El módulo SGA ya cuenta con `sgav2_receptions` (recepciones pendientes de procesar → `SgaReceptionList`) que navega al formulario de registro (`SgaAlbaranForm`). El nuevo módulo `sgav2_albaran_receptions` es una **vista de consulta/seguimiento** de todas las recepciones (incluidas las procesadas), donde el usuario solo necesita ver el estado, las líneas y las fotografías — no editar. Pertenece al módulo **SGA** (Gestión de Almacenes).

---

## Análisis Técnico

### Endpoints observados (network inspector)

| Acción | Método | Ruta |
|--------|--------|------|
| Listado paginado | GET | `api/v1/sga/albaran/receptions/list?isList=true&search=&paginate=10&page=N` |
| Detalle por ID | GET | `api/v1/sga/albaran/receptions/{id}` |

> El campo `id` del item del listado es el que se pasa al endpoint de detalle.

### Campos del listado (API → columna UI)

| Campo API | Columna visible |
|-----------|----------------|
| `id_albaran` | Nº Albarán |
| `reception_date` | Fecha recepción |
| `warehouse` | Almacén |
| `n_pedido` | Nº Pedido |
| `status` | Estado (badge coloreado) |
| `images_count` | Fotos |
| `lines_pending` | Líneas pendientes |
| `lines_total` | Líneas totales |
| `created_at` | Creado |
| `updated_at` | Actualizado |
| `id` (oculto `#id`) | Para petición de detalle |

### Campos del detalle (`/receptions/{id}`)

**Header**: número de albarán, fecha de recepción, badge de estado  
**Cards de info**: Almacén, Nº Pedido, Proveedor, Líneas (total / pendientes)  
**Sección Fotografías**: contador badge + lista de imágenes o mensaje "Sin fotografías adjuntas"  
**Tabla de líneas**:

| Campo | Descripción |
|-------|-------------|
| `sku` / `product_code` | SKU |
| `description` / `short_desc` | Descripción |
| `quantity` | Cantidad |
| `unit_price` | P. Unitario |
| `slot` | Slot (ubicación) |
| `status` | Estado línea (badge: Validado=verde, Pendiente=naranja) |
| `observations` | Observaciones |

### Colores de estado

```dart
const statusColors = {
  'processed': Colors.green,
  'pending': Colors.orange,
  'partial': Colors.indigo,
};
const statusLabels = {
  'processed': 'Procesado',
  'pending': 'Pendiente',
  'partial': 'Parcial',
};
```

### Dependencias y reutilización

- **`MesDataTablePage`** (`lib/pages/mes_data_table_page.dart`) → lista paginada con búsqueda (mismo patrón que `SgaAlbaranList`, `SgaReceptionList`)
- **`GetHttpClientCustom().getDio()`** (`lib/services/httpClient.dart`) → petición de detalle
- **`RoutesV2`** (`lib/config/routes.dart`) → añadir método `sgaAlbaranReceptionList()`
- **`modulesActives`** (`lib/config/modules_actives.dart`) → registrar la clave `sgav2_albaran_receptions`
- **`showModalBottomSheet`** → detalle inline sin cambiar de ruta (mismo UX que el web)
- Componentes existentes: `TitleComponent`, `TextSingleComponent`, `ButtonElevatorComponent`, `BaseAppBar`

### Diferencia clave respecto a `SgaReceptionList`

`SgaReceptionList` filtra `exclude_status=processed` porque su propósito es procesar recepciones pendientes. La nueva página **no aplica ese filtro** — muestra todas las recepciones para consulta/seguimiento.

---

## Plan de Implementación

### Archivos a crear

- `lib/pages/sga_albaran_reception_list.dart` — página principal (StatefulWidget + MesDataTablePage)
- `lib/pages/sga_albaran_reception_detail.dart` — widget del panel de detalle que se muestra en el bottom sheet

### Archivos a modificar

- `lib/config/routes.dart` — añadir método `sgaAlbaranReceptionList({required BuildContext context})`
- `lib/config/modules_actives.dart` — registrar `'sgav2_albaran_receptions'` apuntando al nuevo route

### Pasos ordenados

1. **Crear `sga_albaran_reception_detail.dart`**
   - `StatefulWidget` que recibe `int id` y opcionalmente `Map? preloadedData` (datos del listado para mostrar algo mientras carga)
   - En `initState` llama `GET api/v1/sga/albaran/receptions/{id}` con `getDio(loader: false)` (la pantalla ya está abierta, no queremos loader global)
   - Muestra:
     - Header con color de fondo según estado (verde/naranja/indigo)
     - Row de 4 cards (Almacén, Nº Pedido, Proveedor, Líneas)
     - Sección de Fotografías (contador badge, lista vacía o imágenes)
     - Sección "Líneas del albarán" con tabla (ListView)
   - Botón "Cerrar" en el footer

2. **Crear `sga_albaran_reception_list.dart`**
   - Usa `MesDataTablePage` con:
     - `codeTitle`: `'Recepciones de Albarán'`
     - `urlGet`: `'api/v1/sga/albaran/receptions/list'`
     - Sin `moreFilters` (sin `exclude_status`)
     - `format`: mapea los campos del listado (tabla de arriba), guarda `'#id': element['id']` oculto
     - `onClick`: extrae `element['#id']` y abre `showModalBottomSheet` con `SgaAlbaranReceptionDetail(id: id)`

3. **Modificar `routes.dart`**
   - Añadir import del nuevo widget
   - Añadir método:
     ```dart
     sgaAlbaranReceptionList({required BuildContext context}) {
       Navigator.push(context,
           CupertinoPageRoute(builder: (context) => const SgaAlbaranReceptionList()));
     }
     ```

4. **Modificar `modules_actives.dart`**
   - Añadir entrada en el bloque `// SGA`:
     ```dart
     'sgav2_albaran_receptions': (BuildContext context) {
       RoutesV2().sgaAlbaranReceptionList(context: context);
     },
     ```

---

## Criterios de Aceptación

- [x] El módulo `sgav2_albaran_receptions` aparece en el dashboard cuando el backend lo habilita
- [x] La lista muestra todas las recepciones (pendientes, parciales y procesadas) con las columnas: Nº Albarán, Fecha recepción, Almacén, Nº Pedido, Estado, Fotos, Líneas pendientes, Líneas totales
- [x] El campo Estado en la lista muestra un texto legible en español (Pendiente / Parcial / Procesado)
- [x] Al pulsar una fila se abre un bottom sheet con el detalle completo sin navegar a otra página
- [x] El detalle muestra: header coloreado por estado, 4 cards informativas, sección de fotografías y tabla de líneas del albarán
- [x] La búsqueda por texto en la barra superior filtra la lista correctamente
- [x] El scroll infinito / paginación funciona correctamente al llegar al final de la lista
- [x] Si no hay fotografías, se muestra "Sin fotografías adjuntas"
- [x] El bottom sheet tiene un botón "Cerrar" funcional
- [x] No hay errores de compilación ni warnings de `flutter analyze`

---

## Notas

- **No reutilizar `SgaReceptionList`**: aunque comparten el mismo endpoint, su propósito es distinto (procesar vs. consultar). Crear página nueva evita romper el flujo existente.
- **loader en detalle**: usar `loader: false` en el `getDio` del detalle para no mostrar el dialog de carga global; usar un `CircularProgressIndicator` local dentro del bottom sheet.
- **Imágenes**: la sección de fotografías puede requerir `GET api/v1/sga/albaran/receptions/{id}/images` si el campo `images` no viene en el detalle principal — verificar con la respuesta real de la API antes de implementar.
- La nueva entrada en `modules_actives.dart` debe ir en el bloque `// SGA`, después de `'sgav2_receptions'`.
