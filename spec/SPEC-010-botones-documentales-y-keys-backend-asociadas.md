---
id: SPEC-010
title: Documentación de botones documentales y su key de backend asociada (gmao_operations_edit)
created_at: 2026-07-19T00:00:00
status: draft
---

# SPEC-010: Documentación de botones documentales y su key de backend asociada (gmao_operations_edit)

## Descripción
Documento de referencia que mapea cada botón de tipo documental de la barra superior de la página de edición de operaciones GMAO (`lib/pages/gmao_operations_edit.dart`) con la clave (`key`) del backend de la que obtiene sus datos. El objetivo es dejar registrado, de forma explícita, qué icono muestra qué información, de dónde procede ese dato en la respuesta del backend, y cómo se calcula el contador (badge) que indica al usuario cuántos elementos hay asociados antes de pulsar.

Se documentan los cuatro iconos de la fila superior (`Row` en el `build`) más el icono de monitoreo:

1. Monitoreo (`Icons.note_alt`)
2. Foto del activo (`Icons.photo`)
3. Documentos del activo (`Icons.description`)
4. Manuales del activo (`Icons.book`)
5. Documentos de la orden (`Icons.attach_file`)

## Contexto y Motivación
En la fila superior de `gmao_operations_edit` conviven varios iconos que abren fotos, documentos y manuales. Algunos provienen del **activo** asociado a la orden (`individual.asset`) y otro proviene de la **orden** misma (`file`). Recientemente se añadió a estos iconos un badge contador (`badgeCount`) para que el usuario sepa de antemano cuántos elementos hay asociados.

Como las fuentes de datos son heterogéneas (unas vienen como string JSON dentro del activo, otras como campo directo, otras como JSON en la orden), es fácil confundir de dónde sale cada dato al mantener el código. Este documento sirve como mapa único de "botón → key de backend → forma del dato → cálculo del badge", perteneciente al módulo **GMAO** (mantenimiento).

## Análisis Técnico

### Origen de los datos
Todos los datos se pueblan en `handleRegister()` (aprox. `lib/pages/gmao_operations_edit.dart:630`) y en `handleFiles()` (`lib/pages/gmao_operations_edit.dart:614`), a partir de la respuesta `register` del backend.

- El activo se lee de `register['individual']?['asset']` (variable local `asset01`, `gmao_operations_edit.dart:680`).
- `docs` y `manuals` se parsean desde strings JSON (`gmao_operations_edit.dart:681-696`).
- `generalDocInterface` (tipo `GmaoAssetInterface`) se construye en `gmao_operations_edit.dart:734`.
- `files` (tipo `List<Map>`) se puebla desde `register['file']` (JSON) en `handleFiles()` (`gmao_operations_edit.dart:614-627`).

### Componentes reutilizados
- `ButtonIconComponent` (`lib/components/button_icon_component.dart`): ahora soporta parámetro opcional `badgeCount`; envuelve el icono en un `Badge` de Material cuando `badgeCount > 0`.
- `boolColor(...)`: atenúa el color del icono cuando no hay elementos.
- `showDialogComponent`, `TitleComponent`, `ButtonElevatorComponent`, `downloadFile`, `snackBarFinalErrorFull`.
- `FilesListDocuments` (`lib/components/files_list_component.dart`): lista de documentos de la orden que también consume `files`.

### Tabla de mapeo: botón → key backend

| Botón (icono) | Fuente en `register` (key backend) | Variable en Flutter | Forma del dato | Cálculo del badge |
|---|---|---|---|---|
| Monitoreo (`Icons.note_alt`) | — (no documental; depende de `showBtnMonitoreo()` / `monitoreoInterface`) | `monitoreoInterface` | objeto monitoreo | sin badge |
| Foto del activo (`Icons.photo`) | `individual.asset.photo` | `generalDocInterface.photo` | `String?` (URL única) | `1` si hay foto no vacía, si no `0` |
| Documentos del activo (`Icons.description`) | `individual.asset.documents` | `generalDocInterface.docs` | `String` JSON → `List<{name,url}>` | `generalDocInterface.docs.length` |
| Manuales del activo (`Icons.book`) | `individual.asset.manual` | `generalDocInterface.manuals` | `String` JSON → `List<{name,url}>` | `generalDocInterface.manuals.length` |
| Documentos de la orden (`Icons.attach_file`) | `file` (raíz de `register`) | `files` | `String` JSON → `List<Map{name,url}>` | `files.length` |

### Notas técnicas relevantes
- `documents` y `manual` del activo solo se parsean si son `String` y contienen la subcadena `'url'` (`gmao_operations_edit.dart:681-696`); de lo contrario quedan como lista vacía.
- `register['file']` se decodifica con `jsonDecode` solo si no es `null` ni cadena vacía (`gmao_operations_edit.dart:615-616`).
- La foto es un caso especial: no es una lista, es una URL única, por eso su badge es binario (0/1) y además se valida con `generalDocInterface.isValidPhoto()` para decidir si se previsualiza o se descarga directamente.
- Los elementos de `files` son `Map` con acceso `e['url']` y `e['name']`; los de `docs`/`manuals` son `GeneralDocInterface` con acceso `e.url` y `e.name`.

## Plan de Implementación

### Archivos a crear
- `spec/SPEC-010-botones-documentales-y-keys-backend-asociadas.md` — este documento de referencia (ya es el entregable principal de la tarea).

### Archivos a modificar
- Ninguno obligatorio. Este spec es documental. Opcionalmente, se pueden añadir comentarios en `lib/pages/gmao_operations_edit.dart` sobre cada `ButtonIconComponent` indicando su key de backend, referenciando este documento.

### Pasos ordenados
1. Verificar que la tabla de mapeo sigue reflejando el código actual de `gmao_operations_edit.dart` (iconos de la fila superior y sus `onPressed`/`badgeCount`).
2. (Opcional) Añadir un comentario de una línea sobre cada `ButtonIconComponent` con la key backend correspondiente.
3. Mantener este documento actualizado si se añade/elimina algún botón documental o cambia el origen del dato.

## Criterios de Aceptación
- [ ] El documento lista los 5 iconos de la fila superior de `gmao_operations_edit`.
- [ ] Cada botón documental tiene identificada su key exacta del backend (`photo`, `documents`, `manual`, `file`).
- [ ] Se indica la variable Flutter, la forma del dato y el cálculo del badge de cada botón.
- [ ] Se distingue claramente qué botones provienen del activo (`individual.asset`) y cuál de la orden (`file`).

## Notas
- El icono de monitoreo se incluye por completitud de la fila, aunque no es un botón documental y no lleva badge.
- Alternativa descartada: incrustar toda esta información como comentarios extensos en el código; se prefiere un spec centralizado para no saturar el `build()`.
- Dependencia: el badge requiere Material 3 (widget `Badge`, Flutter 3.7+), ya usado en `ButtonIconComponent`.
