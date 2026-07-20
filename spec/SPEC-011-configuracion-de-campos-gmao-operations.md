---
id: SPEC-011
title: Configuración de campos (app-card-field-config) en gmao_operations_list y gmao_operations_edit
created_at: 2026-07-20T00:00:00
status: draft
---

# SPEC-011: Configuración de campos (app-card-field-config) en gmao_operations_list y gmao_operations_edit

## Descripción
Documento de referencia que explica cómo funciona el sistema de **campos configurables desde el backend** en el módulo GMAO de órdenes: qué campos se muestran/ocultan, en qué orden, y cómo se propaga la configuración desde el listado (`lib/pages/gmao_operations_list.dart`) hasta el detalle/edición (`lib/pages/gmao_operations_edit.dart`).

Cubre:
- El endpoint de configuración `api/v1/gmao/app-card-field-config` (y su hermano `api/v1/gmao/app-tab-config`).
- El modelo interno `_CardField` (key, label, sort_order) y el mapa de extractores `_kFieldExtractors`.
- El comportamiento **con configuración** vs. **fallback sin configuración**.
- Cómo se transfieren las keys habilitadas al detalle y cómo `_isFieldEnabled(key)` decide la visibilidad de cada campo.
- Cómo añadir una nueva key configurable (ejemplo real: `created_at` → "Fecha de creación").

## Contexto y Motivación
Cada tenant/instalación GMAO necesita mostrar un subconjunto distinto de campos en las tarjetas del listado de órdenes y en la pantalla de detalle. En lugar de hardcodear por tenant, el backend expone una configuración de campos habilitados (con etiqueta y orden), y la app la respeta. Esto pertenece al módulo **GMAO (mantenimiento)**, flujo de "Órdenes pendientes".

El problema que resuelve: permitir activar/desactivar y reordenar campos por instalación sin recompilar la app, manteniendo un fallback razonable cuando el backend no devuelve configuración.

## Análisis Técnico

### 1. Fuente de la configuración
En `gmao_operations_list.dart`, `_loadConfigs()` (aprox. `:279`) hace dos peticiones en paralelo:

- `api/v1/gmao/app-tab-config` → pestañas dinámicas (`_DynTab`: `key`, `label`).
- `api/v1/gmao/app-card-field-config` → campos de tarjeta (`_CardField`: `key`, `label`, `sortOrder`).

Ambas respuestas se aceptan como `List` directa o como `Map` con clave `data` que contenga la lista. Sólo se toman los elementos con `enabled == true`. Los campos se ordenan por `sort_order` ascendente:

```dart
final enabledFields = (fieldList as List)
    .where((f) => f['enabled'] == true)
    .map((f) => _CardField(
          key: f['key'] as String,
          label: f['label'] as String,
          sortOrder: (f['sort_order'] as num?)?.toInt() ?? 0,
        ))
    .toList()
  ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
```

Si la petición falla, `_configsLoaded` se pone en `true` igualmente y se cae al layout por defecto (fallback).

### 2. Modelo y extractores (`gmao_operations_list.dart`)
- `_CardField` (`:56`): representa un campo habilitado (`key`, `label`, `sortOrder`).
- `_kFieldExtractors` (`:19`): `Map<String, String Function(Map)>` que traduce **key de config → valor crudo del elemento de la API**. La `key` del backend debe existir en este mapa para que el campo tenga valor; si no existe, el valor sale como cadena vacía.

Keys soportadas actualmente: `code`, `title`, `description`, `status`, `priority`, `asset`, `start_date`, `created_at`, `technician`, `speciality`, `building`, `estimated_time`, `maintenance_type`.

### 3. Render del listado (`_formatElement`, `:358`)
`_formatElement` construye el `Map` que pinta cada tarjeta:

- Siempre incluye metadatos: `gp_id` (navegación) y `#gp_state` (color; el listado ignora keys con `#`).
- **Con configuración** (`_enabledFields` no vacío): recorre `_enabledFields` en su orden y para cada uno usa `_kFieldExtractors[field.key]`, asignando `result[field.label] = extractor(e)`. El **orden visual** lo define `sort_order`; la **etiqueta** la define `label` del backend.
- **Fallback sin configuración** (`_enabledFields` vacío): layout fijo hardcodeado (estado, fecha de inicio, activo, horas estimadas, solicitante, prioridad, descripción, tipo de mantenimiento).

El mismo mecanismo se reutiliza en la **vista offline** (`_OfflineOperationsList`, `:599`), que también consulta `_kFieldExtractors[f.key]` para construir título/subtítulo de cada tarjeta cacheada.

### 4. Propagación al detalle
Al abrir una orden, el listado navega pasando las keys habilitadas:

```dart
RoutesV2().gmaoViewTechnicalTimers(
  id: element['gp_id'],
  context: context,
  enabledFields: _enabledFields.map((f) => f.key).toList());
```

`GmaoOperationsEditPage` recibe `List<String> enabledFields` (`:49`). Nota importante: al detalle sólo viajan las **keys** (no labels ni sort_order).

### 5. Render del detalle (`gmao_operations_edit.dart`)
`_isFieldEnabled(String key)` (`:121`) decide la visibilidad:

```dart
bool _isFieldEnabled(String key) {
  if (widget.enabledFields.isEmpty) return true; // sin config → mostrar todo
  return widget.enabledFields.contains(key);
}
```

En `build()` cada campo se envuelve en `if (_isFieldEnabled('<key>'))`. A diferencia del listado, **el orden en el detalle es fijo** (el layout hardcodeado del `build`), no se reordena por `sort_order`; sólo se respeta la visibilidad. Cada campo lee su valor de un `TextEditingController`/`SelectComponent` que se puebla en `handleRegister()` desde la respuesta del backend.

Keys que el detalle sabe pintar: `asset`, `title`, `building`, `technician`, `priority`, `status`, `start_date`, `created_at`, `description`, `speciality`, `estimated_time`, `maintenance_type`.

### 6. Diferencias clave listado vs. detalle

| Aspecto | Listado (`_list`) | Detalle (`_edit`) |
|---|---|---|
| Fuente de config | Fetch propio a `app-card-field-config` | Recibe sólo las `keys` vía `enabledFields` |
| Etiqueta mostrada | `label` del backend | Label hardcodeado en el widget |
| Orden | `sort_order` del backend | Orden fijo del `build()` |
| Fallback (sin config) | Layout fijo alternativo | Muestra **todos** los campos conocidos |
| Traducción key→valor | `_kFieldExtractors` | Controllers poblados en `handleRegister` |

### 7. Riesgos / puntos de atención
- **Doble punto de verdad de keys**: una key nueva debe añadirse tanto en `_kFieldExtractors` (listado) como en el `build` del detalle; si sólo se añade en uno, queda inconsistente.
- **Labels divergentes**: el listado usa el label del backend y el detalle uno hardcodeado; pueden no coincidir textualmente.
- **Nombre exacto del campo en la API**: el extractor y el controller asumen el nombre crudo (p. ej. `created_at`). Si el backend lo anida o lo renombra, hay que ajustar ambos.

## Plan de Implementación

### Archivos a crear
- `spec/SPEC-011-configuracion-de-campos-gmao-operations.md` — este documento (entregable principal).

### Archivos a modificar
- Ninguno obligatorio (documental). Referencia de los archivos involucrados:
  - `lib/pages/gmao_operations_list.dart` — `_kFieldExtractors`, `_CardField`, `_loadConfigs`, `_formatElement`, navegación con `enabledFields`.
  - `lib/pages/gmao_operations_edit.dart` — `enabledFields`, `_isFieldEnabled`, controllers y bloques `if (_isFieldEnabled(...))` del `build`.

### Pasos ordenados (receta: añadir una nueva key configurable)
Ejemplo con `created_at` → "Fecha de creación" (ya implementado):
1. **Listado**: añadir el extractor en `_kFieldExtractors`:
   `'created_at': (e) => e['created_at']?.toString() ?? ''`.
2. **Detalle**: declarar un `TextEditingController createdAtController`.
3. **Detalle**: poblarlo en `handleRegister()` dentro del `setState`:
   `createdAtController.text = register['created_at']?.toString() ?? '';`.
4. **Detalle**: añadir el bloque en `build()` gated por `if (_isFieldEnabled('created_at'))` con su label.
5. **Backend**: habilitar la key `created_at` en `app-card-field-config` (con `label` y `sort_order`) para que sea visible; sin habilitarla no aparece (salvo en el detalle bajo el fallback "sin config", que muestra todo).

## Criterios de Aceptación
- [ ] El documento describe el endpoint `app-card-field-config` y el parseo de `enabled`/`sort_order`.
- [ ] Explica `_kFieldExtractors`, `_CardField`, `_formatElement` y el fallback del listado.
- [ ] Explica la propagación de keys al detalle y el papel de `_isFieldEnabled`.
- [ ] Deja una receta reproducible para añadir una key nueva (usando `created_at` como ejemplo).
- [ ] Señala los riesgos (doble punto de verdad de keys, labels divergentes, nombre exacto en API).

## Notas
- El sistema de pestañas dinámicas (`app-tab-config` / `_DynTab`) comparte el mismo `_loadConfigs` pero es independiente de los campos de tarjeta; se menciona sólo como contexto.
- Alternativa descartada: unificar labels/orden entre listado y detalle enviando toda la config (`label` + `sort_order`) también al detalle. No se hace hoy: el detalle sólo recibe keys y usa layout fijo.
- El fallback del detalle (`enabledFields` vacío ⇒ mostrar todo) preserva el comportamiento anterior para instalaciones sin configuración.
