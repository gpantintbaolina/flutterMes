---
id: SPEC-008
title: Refactor GmaoMonitoreoShow para soportar grupos sin individualAssetId
created_at: 2026-05-25T00:00:00
status: done
---

# SPEC-008: Refactor GmaoMonitoreoShow para soportar grupos sin individualAssetId

## Descripción

La página `GmaoMonitoreoShow` agrupa y filtra mediciones usando `individualAssetId` como discriminador único de grupo. El backend ahora puede devolver grupos de puntos de monitoreo sin activo individual asignado (`individual_asset_id: null`). En ese caso, se debe usar el campo `name` de `GmaoTemplatePointsGrupedInterface` como discriminador alternativo.

**Regla clave:** el cambio aplica **solo y solo si** `individualAssetId` llega null. Si el grupo tiene id, el comportamiento es idéntico al actual. No hay cambio en la lógica de envío de datos al backend.

## Contexto y Motivación

Módulo: **GMAO** — Monitoreo de órdenes de mantenimiento.

Hasta ahora, cada plantilla de monitoreo agrupaba sus puntos de medición por activo individual (`individual_asset_id`). El nuevo caso de uso permite plantillas de monitoreo generales no asociadas a activos específicos, donde los grupos se identifican únicamente por nombre. Sin este cambio, `fromJson` crashea en runtime al intentar asignar `null` a un campo `int` no-nullable.

## Análisis Técnico

### Problema raíz: campos no-nullable que reciben null

`GmaoTemplatePointsGrupedInterface.individualAssetId` es `int` (non-nullable), pero `json['individual_asset_id']` puede llegar `null`. Mismo problema en `GmaoTemplatePointsGrupedParamsInterface.individualAssetId`.

### Estrategia: groupKey como discriminador unificado

Introducir el concepto de `groupKey` (`String`) que abstrae el discriminador:
- Si `individualAssetId != null` → `groupKey = 'id_$individualAssetId'`  
- Si `individualAssetId == null` → `groupKey = 'name_$name'`

Este string se propaga desde `GmaoTemplatePointsGrupedInterface` a cada uno de sus `GmaoTemplatePointsGrupedParamsInterface` durante la construcción, porque los params no tienen acceso al `name` del grupo padre.

### Estado en la página

El estado `int? individualAssetId` en `_GmaoMonitoreoShowState` pasa a ser `String? selectedGroupKey`. El `SelectComponent` ya usa `dynamic` para su `value`, por lo que el cambio de tipo no requiere modificar el componente.

### Funciones afectadas en gmao_monitoreo_show.dart

| Función | Cambio |
|---|---|
| `listMediciones()` | `e.individualAssetId == individualAssetId` → `e.groupKey == selectedGroupKey` |
| `findFirstsMeditionWhere` | parámetro `int individualAssetIdVAR` → `String groupKey` |
| `listRequiredFormsByAsset` | parámetro `int individualAssetIdVAR` → `String groupKey` |
| `listFormsAllByAsset` | parámetro `int individualAssetIdVAR` → `String groupKey` |
| `findFirstsMeditionJustRequiredWhere` | parámetro `int individualAssetIdVAR` → `String groupKey` |
| `searchNext()` | lee `validator.first.groupKey` en vez de `.individualAssetId` |
| Stats en `build()` | todos los call-sites de las funciones anteriores |
| `handleInit()` | reset: `selectedGroupKey = null` |
| `SelectComponent` items | `value: e.individualAssetId` → `value: e.groupKey` |
| `SelectComponent` value | `value: individualAssetId` → `value: selectedGroupKey` |

### Análisis de riesgos

| Riesgo | Impacto | Mitigación |
|---|---|---|
| Grupos con `individualAssetId == null` Y `name == null` | Todos colapsarían en `groupKey = 'name_null'` | No se da en la práctica según el backend; no requiere defensa extra |
| `handleSend()` usa `e.individualAssetId` en params | Ninguno — no afecta lógica de envío | Sin cambios en `handleSend` |
| `GmaoTemplatePointsGrupedParamsInterface.fromJson` no recibe groupKey | Crash si se llama de forma directa fuera del padre | Solo se llama desde el `fromJson` del padre; se documenta la dependencia |

## Plan de Implementación

### Archivos a crear
_(ninguno)_

### Archivos a modificar

- `lib/interfaces_frontend/gmao_template_points_gruped_interface.dart` — nullable + getter groupKey + inyección al fromJson de params
- `lib/interfaces_frontend/gmao_template_points_gruped_params_interface.dart` — nullable + campo groupKey + param en fromJson
- `lib/pages/gmao_monitoreo_show.dart` — renombrar estado, refactorizar 7 métodos y 2 SelectComponent calls

### Pasos ordenados

1. **`gmao_template_points_gruped_params_interface.dart`**
   - Cambiar `final int individualAssetId` → `final int? individualAssetId`
   - Añadir `final String groupKey`
   - Actualizar constructor: añadir `required this.groupKey`
   - Actualizar `fromJson`: añadir parámetro nombrado `{required String groupKey}` y pasarlo al constructor
   - Actualizar `fromJson`: `individualAssetId: json['individual_asset_id'] as int?`

2. **`gmao_template_points_gruped_interface.dart`**
   - Cambiar `final int individualAssetId` → `final int? individualAssetId`
   - Añadir getter: `String get groupKey => individualAssetId != null ? 'id_$individualAssetId' : 'name_$name';`
   - Actualizar `fromJson`: calcular `groupKey` localmente antes de crear los params
   - Pasar `groupKey` a cada `GmaoTemplatePointsGrupedParamsInterface.fromJson(e, groupKey: gKey)`
   - Actualizar `fromJson`: `individualAssetId: json['individual_asset_id'] as int?`

3. **`gmao_monitoreo_show.dart`**
   - Renombrar estado: `int? individualAssetId` → `String? selectedGroupKey`
   - `handleInit()`: `individualAssetId = null` → `selectedGroupKey = null`
   - `listMediciones()`: predicado `e.individualAssetId == individualAssetId` → `e.groupKey == selectedGroupKey`
   - `findFirstsMeditionWhere({required int individualAssetIdVAR})` → `findFirstsMeditionWhere({required String groupKey})` y filtro `e.first.groupKey == groupKey`
   - `listRequiredFormsByAsset({required int individualAssetIdVAR})` → `({required String groupKey})` ídem
   - `listFormsAllByAsset({required int individualAssetIdVAR})` → `({required String groupKey})` ídem
   - `findFirstsMeditionJustRequiredWhere({required int individualAssetIdVAR})` → `({required String groupKey})` ídem
   - `searchNext()`: `validator.first.individualAssetId` → `validator.first.groupKey`; `setState(() { individualAssetId = ... })` → `setState(() { selectedGroupKey = ... })`
   - `SelectComponent` items: `value: e.individualAssetId` → `value: e.groupKey`
   - `SelectComponent` value/onChanged: `value: individualAssetId` → `value: selectedGroupKey`, `onChanged: (a) { setState(() { individualAssetId = a; }); }` → `selectedGroupKey = a`
   - Stats en `build()`: todos los call-sites `...(individualAssetIdVAR: individualAssetId ?? 0)` → `...(groupKey: selectedGroupKey ?? '')`
   - Condición de carga: `individualAssetId == null` → `selectedGroupKey == null`

## Criterios de Aceptación

- [x] App compila sin errores con `flutter analyze`
- [x] Cuando el backend devuelve grupos CON `individual_asset_id`: el selector muestra los activos, el filtrado y las estadísticas funcionan igual que antes
- [x] Cuando el backend devuelve grupos SIN `individual_asset_id` (`null`): no hay crash en `fromJson`, el selector muestra los nombres de grupo, el filtrado y las estadísticas funcionan correctamente por nombre
- [x] Mezcla de grupos con y sin id en la misma plantilla: cada grupo aparece como opción independiente y filtra solo sus mediciones
- [x] `handleSend()` sigue enviando todos los puntos correctamente en ambos casos
- [x] `searchNext()` navega al grupo/medición correcto en ambos casos

## Notas

- El parámetro `groupKey` en `GmaoTemplatePointsGrupedParamsInterface.fromJson` es un breaking change del factory: solo se llama desde `GmaoTemplatePointsGrupedInterface.fromJson`, así que no hay otros call-sites afectados en el proyecto.
- Alternativa descartada: cambiar `selectedGroupKey` a `dynamic` — evitado por ambigüedad de tipo en el estado.
- Alternativa descartada: pasar el `name` del grupo al JSON de cada param (requeriría modificar el backend o manipular el JSON en cliente antes del parse).
- `SelectComponent` usa `dynamic` para `value` → no requiere cambios en el componente.
