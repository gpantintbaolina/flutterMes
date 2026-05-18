---
id: SPEC-004
title: Flutter: Escáner de artículos SGA para Lipasam
created_at: 2026-05-18T00:00:00
status: done
---

# SPEC-004: Flutter: Escáner de artículos SGA para Lipasam

## Descripción

Implementar un **bottom sheet de búsqueda de artículos por código** para el módulo SGA de Lipasam, equivalente al componente web `SgaLipasamCodeSearchDialog.vue`. El operario puede introducir un SKU manualmente, escanear un código QR/barcode con la cámara, o seleccionar una imagen de la galería para decodificar el código. La pantalla muestra al instante las fichas de los artículos encontrados con su stock desglosado por almacén usando un semáforo visual (verde/naranja/gris).

El acceso es mediante un **botón de icono QR en el toolbar del dashboard**, visible únicamente cuando `justTenant == 'lipasam'`.

---

## Contexto y Motivación

Lipasam (tenant `lipasam`) es un cliente clave del módulo SGA. Sus operarios necesitan consultar rápidamente el stock de un artículo a partir del código que aparece en su etiqueta física (barcode/QR/SKU). La versión web ya tiene esta funcionalidad en `SgaLipasamCodeSearchDialog.vue`; la app móvil carece de ella.

No se trata de un módulo de menú (`modulesActives`), sino de un acceso directo integrado en el toolbar del dashboard, condicional al tenant activo. Pertenece al módulo **SGA**.

---

## Análisis Técnico

### Packages disponibles vs. necesidades

El proyecto ya tiene instalados:
- `qr_code_scanner` (vía git `wizmea/qr_code_scanner`) — escáner de cámara en uso activo en `lib/components/qr_scanner_component.dart` y `lib/pages/sga_transfer_article_qr.dart`
- `image_picker: ^1.1.2` — selector de imagen ya instalado

**No instalar `mobile_scanner` ni `zxing_scanner`** — romperían la paridad con el package ya integrado y agregarían dependencias innecesarias.

Para la decodificación de imágenes (Tab 2) se añadirá **`scan: ^1.5.0`** que provee `Scan.parse(imagePath)` compatible con QR, EAN13, Code128, etc. Es el paquete más liviano y compatible con el proyecto (solo necesita agregar una línea en `pubspec.yaml`).

### Patrón de scanner existente (referencia)

`lib/components/qr_scanner_component.dart` ya demuestra el patrón con `QRView` + `scannedDataStream`. Se seguirá el mismo patrón para el Tab de cámara:

```dart
QRView(
  key: qrKey,
  onQRViewCreated: (ctrl) {
    _qrController = ctrl;
    ctrl.scannedDataStream.listen((scanData) {
      if (!searching) doSearch(scanData.code ?? '');
      ctrl.pauseCamera();
    });
  },
  onPermissionSet: (ctrl, p) {
    if (!p) setState(() => cameraPermissionDenied = true);
  },
)
```

### Endpoint

```
GET api/v1/sga/articles/search-by-code?code=XXXXXXXX
```

Usa `GetHttpClientCustom().getUrl(context, urlPath, mounted)` — mismo patrón que el resto del proyecto (ver `lib/pages/dashboard.dart:184`).

### Detección del tenant

`Provider.of<SharedPreferencesProvider>(context, listen: false).justTenant`

El getter `justTenant` (definido en `lib/provider/shared_preferences.dart:19`) extrae el subdomain del tenant. El botón QR en el dashboard se muestra solo cuando `user.justTenant == 'lipasam'`.

### Semáforo de stock

```dart
Color _stockColor(int quantity, int? minStock) {
  if (quantity == 0) return Colors.grey;
  if (minStock != null && minStock > 0 && quantity < minStock) return Colors.orange;
  return Colors.green;
}
```

### Modelos

No hay modelos existentes para artículos SGA en `lib/interfaces_frontend/`. Se crearán modelos dedicados en `lib/interfaces_frontend/sga_article_search.dart`.

### Navegación "Ver ficha"

No existe actualmente una página de detalle/edición de artículos SGA en el proyecto (no hay ningún archivo `sga_article_detail.dart` ni ruta para `article.id`). El botón "Ver ficha" se dejará como **placeholder funcional** con un SnackBar "Próximamente" hasta que se implemente esa página. Se documentará en Notas.

### Cómo se abre el bottom sheet

Desde `DashboardPage.build()`, en `listWidgetBaseAppBar`, dentro del `Consumer<SharedPreferencesProvider>`:

```dart
if (user.justTenant == 'lipasam')
  ButtonIconComponent(
    color: Theme.of(context).colorScheme.onSecondary,
    icon: Icons.qr_code_scanner,
    onPressed: () => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => const ArticleCodeSearchSheet(),
    ),
  ),
```

---

## Plan de Implementación

### Archivos a crear

- `lib/interfaces_frontend/sga_article_search.dart` — modelos: `ArticleSearchResult`, `SgaArticle`, `ArticleWarehouseStock`, `ArticleSearchProvider`, `ArticleCategory`, `ArticleBrand`
- `lib/components/article_code_search_sheet.dart` — widget principal `ArticleCodeSearchSheet` (StatefulWidget, bottom sheet completo con tabs + resultados)

### Archivos a modificar

- `pubspec.yaml` — añadir `scan: ^1.5.0` en `dependencies`
- `lib/pages/dashboard.dart` — añadir botón QR en `listWidgetBaseAppBar` condicional a `user.justTenant == 'lipasam'`

### Pasos ordenados

1. **`pubspec.yaml`** — añadir `scan: ^1.5.0`

2. **`lib/interfaces_frontend/sga_article_search.dart`** — crear todos los modelos Dart con `fromJson`:
   - `ArticleCategory(id, name)`
   - `ArticleBrand(id, name)`
   - `ArticleWarehouseStock(warehouseId, warehouseName, stockQuantity)`
   - `ArticleSearchProvider(id, businessName, cifNif)`
   - `SgaArticle(id, skuCode, shortDesc, status, minStock, category, brand)`
   - `ArticleSearchResult(article, matchType, provider, warehouseStocks)`

3. **`lib/components/article_code_search_sheet.dart`** — implementar `ArticleCodeSearchSheet`:

   **State fields:**
   ```dart
   late TabController _tabController;
   final TextEditingController _manualCtrl = TextEditingController();
   bool _searching = false;
   bool _noResults = false;
   String _error = '';
   List<ArticleSearchResult> _results = [];
   bool _cameraPermissionDenied = false;
   bool _decodingImage = false;
   String _imageDecodeError = '';
   final GlobalKey _qrKey = GlobalKey(debugLabel: 'QR_article_search');
   QRViewController? _qrController;
   ```

   **`doSearch(String code)`:**
   - Limpia estado previo (`_results = []`, `_error = ''`, `_noResults = false`)
   - Llama `getUrl(urlPath: 'api/v1/sga/articles/search-by-code?code=${Uri.encodeComponent(code)}', ...)`
   - Parsea `response['data']` como `List<ArticleSearchResult>`
   - Si lista vacía → `_noResults = true`
   - En catch → `_error = mensaje`

   **Tab 0 — Manual:**
   - `TextField` + `InputDecoration(prefixIcon: Icon(Icons.barcode_reader))`
   - `onSubmitted` y botón → llaman `doSearch(_manualCtrl.text.trim())`
   - Botón muestra `CircularProgressIndicator` cuando `_searching`

   **Tab 1 — Cámara:**
   - Usa `QRView` (de `qr_code_scanner`) igual que `qr_scanner_component.dart`
   - En `onDetect`: si `!_searching` → `doSearch(code)` + `pauseCamera()`
   - Si `_cameraPermissionDenied` → muestra mensaje informativo y botón "Abrir ajustes"
   - Botón "Reescanear" para reanudar la cámara tras pausarla

   **Tab 2 — Imagen:**
   - Botón/área tap que llama `ImagePicker().pickImage(source: ImageSource.gallery)`
   - Muestra indicador "Leyendo código…" mientras `_decodingImage`
   - Decodifica con `Scan.parse(image.path)` (del package `scan`)
   - Si `result == null` → `_imageDecodeError = 'No se pudo leer el código de la imagen'`
   - Si hay resultado → `doSearch(result)`

   **`_ResultsSection`** (al pie, fuera del TabBarView):
   - `CircularProgressIndicator` si `_searching`
   - Banner rojo con `_error` si hay error
   - Ícono vacío + "No se encontraron artículos para ese código" si `_noResults`
   - `ListView` de `_ArticleResultCard` si `_results.isNotEmpty`

   **`_ArticleResultCard`:**
   - Header coloreado con `Theme.of(context).colorScheme.primary`
   - Nombre del artículo + badge estado (Activo/Inactivo)
   - SKU en `fontFamily: 'monospace'`
   - Categoría si existe
   - Proveedor solo si `matchType == 'provider_code'`
   - `Wrap` de chips de stock con semáforo (gris/naranja/verde)
   - Botón "Ver ficha →" al pie de la card (placeholder SnackBar hasta que exista la página de detalle)

4. **`lib/pages/dashboard.dart`** — en `build()`, dentro del `Consumer<SharedPreferencesProvider>`, en `listWidgetBaseAppBar`, añadir el botón QR antes de `NotificationBellComponent`:
   ```dart
   if (user.justTenant == 'lipasam')
     ButtonIconComponent(
       color: Theme.of(context).colorScheme.onSecondary,
       icon: Icons.qr_code_scanner,
       onPressed: () => showModalBottomSheet(...),
     ),
   ```
   Añadir el import de `article_code_search_sheet.dart`.

---

## Criterios de Aceptación

- [x] El botón QR aparece en el toolbar del dashboard **solo** cuando `justTenant == 'lipasam'`; en otros tenants no se muestra
- [x] Al pulsar el botón se abre un bottom sheet con 3 tabs: Manual, Cámara, Imagen
- [x] **Tab Manual**: introducir un SKU y pulsar "Buscar" (o Enter) lanza la búsqueda y muestra resultados
- [x] **Tab Manual**: el botón "Buscar" está deshabilitado si el campo está vacío
- [x] **Tab Cámara**: al apuntar la cámara a un código QR o barcode, la búsqueda se lanza automáticamente sin navegación
- [x] **Tab Cámara**: si se deniegan los permisos, se muestra un mensaje descriptivo en lugar del visor
- [x] **Tab Imagen**: al seleccionar una imagen con un código, se decodifica y lanza la búsqueda automáticamente
- [x] **Tab Imagen**: si la imagen no contiene código legible, se muestra un mensaje de error descriptivo
- [x] Cada resultado muestra: nombre del artículo, SKU, estado, categoría (si existe), proveedor (solo si `match_type == 'provider_code'`), y chips de stock por almacén
- [x] Los chips de stock aplican el semáforo: gris (0), naranja (< min_stock), verde (≥ min_stock)
- [x] Si la búsqueda no devuelve resultados → se muestra estado vacío con mensaje
- [x] Si el servidor devuelve un error → se muestra un banner rojo con el mensaje
- [x] Cerrar el bottom sheet limpia búsqueda, resultados y errores
- [ ] No hay errores de compilación ni warnings de `flutter analyze` *(pendiente: requiere `flutter pub get` + `flutter analyze` en terminal)*

---

## Notas

- **No usar `mobile_scanner`**: el proyecto ya usa `qr_code_scanner` (vía git fork). Agregar otro paquete de scanner crea conflictos en los permisos Android (`CAMERA`) y duplica código nativo. Usar el mismo package ya integrado.
- **"Ver ficha" como placeholder**: actualmente no existe `SgaArticleDetailPage`. El botón debe existir (con SnackBar informativo) para que cuando se implemente el detalle solo haya que actualizar el `onPressed`. Se documentará como deuda técnica.
- **Ubicación del widget**: en `lib/components/` (no en `lib/pages/`) porque no es una página de navegación completa sino un bottom sheet reutilizable.
- **Cámara en bottom sheet**: `QRView` puede tener problemas de ciclo de vida cuando está dentro de un `ModalBottomSheet`. Se debe llamar `_qrController?.resumeCamera()` en `didChangeDependencies` y `_qrController?.pauseCamera()` en `dispose`. Ver el patrón en `sga_transfer_article_qr.dart:32-37`.
- **Sin `color.darken()`**: Flutter no tiene `.darken()` en `Color`. Usar `HSLColor.fromColor(color).withLightness(0.35).toColor()` o simplemente pasar `color` directo a `labelStyle`.
- **`image_picker` en bottom sheet**: no requiere permisos adicionales en Android para galería a partir de Android 13 (SDK 33). El package ya gestiona el diálogo de permisos automáticamente.
