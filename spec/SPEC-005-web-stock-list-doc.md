# Documentación de implementación: Página Stock List (SGA)

> Documento generado a partir de la implementación Flutter en `lib/pages/sga_stock_list.dart`.
> Destinado a la IA que implementará la versión web equivalente.

---

## 1. Descripción general

Página que muestra el **listado paginado de stock por slot** del almacén SGA.  
Cada fila representa un artículo en una ubicación (slot) concreta.  
Según el tipo de dependencia del slot, aparece un botón de acción distinto o ninguno.

---

## 2. Endpoint principal

```
GET api/v1/sga/location/slots/stock/list
  ?isList=true
  &include_quarantine=true
  &include_returns=true
  &search={texto}          ← búsqueda libre, opcional
  &paginate=10
  &page={n}
```

### Estructura de cada elemento de la respuesta

```jsonc
{
  "id": 42,                         // stock record ID
  "slot_id": 7,                     // ID del slot origen (clave para el traslado)
  "article_id": 19,                 // ID del artículo (clave para el traslado)
  "quantity": 30,                   // cantidad disponible en ese slot

  "article": {
    "sku_code": "ART-001",
    "short_desc": "Tornillo M8"
  },

  "slot": {
    "id": 7,
    "code": "A-01-03",
    "denominacion": "Estantería A",
    "nave": "Nave 1",
    "pasillo": "Pasillo 3",
    "altura": "Nivel 2",
    "profundidad": "Fondo",
    "warehouse_id": 2,              // clave para buscar slots destino
    "dependency_id": 5,             // determina qué botón se muestra (ver sección 4)
    "warehouse": {
      "name": "Almacén Central"
    },
    "dependency": {
      "name": "Proveedores"
    }
  }
}
```

---

## 3. Columnas de la tabla

| Columna      | Origen en la respuesta                          |
|--------------|------------------------------------------------|
| Almacén      | `slot.warehouse.name`                          |
| SKU          | `article.sku_code`                             |
| Artículo     | `article.short_desc`                           |
| Cantidad     | `quantity`                                     |
| Slot         | `slot.code`                                    |
| Denominación | `slot.denominacion`                            |
| Dependencia  | `slot.dependency.name`                         |
| **Acciones** | Botón condicional — ver sección 4              |

---

## 4. Lógica del botón de acciones (condicional por `dependency_id`)

La columna **Acciones** varía según el valor de `slot.dependency_id` de cada fila:

### Caso A — `dependency_id == 6` → Sin botón (cuarentena)
No se muestra ningún botón de acción. La fila es solo lectura.

---

### Caso B — `dependency_id == 5` → Botón "Reincorporación a stock"
Artículos que vienen de la zona de devoluciones/proveedores.  
El botón permite moverlos de vuelta a slots libres del almacén.

**Endpoint de slots destino:**
```
GET api/v1/sga/location/slots/free
  ?paginate=15
  &warehouse_id={slot.warehouse_id}
  &search={texto}          ← opcional, se añade al buscar
```

---

### Caso C — cualquier otro `dependency_id` → Botón "Reenvío a proveedores"
Artículos en stock normal que se quieren enviar a la zona de devoluciones.

**Endpoint de slots destino:**
```
GET api/v1/sga/location/slots/dependency/return/paginated
  ?paginate=15
  &warehouse_id={slot.warehouse_id}
  &search={texto}          ← opcional, se añade al buscar
```

---

## 5. Flujo al pulsar el botón de acción

```
Usuario pulsa el botón
  └─> Abre modal "Trasladar artículo" (bottom sheet / drawer lateral)
        ├─ Muestra cabecera con: nombre artículo, código slot origen, cantidad disponible
        ├─ Campo numérico "Cantidad a trasladar"
        │     • Valor inicial = quantity (cantidad disponible)
        │     • Máximo = quantity (no puede superar el stock)
        │     • Mínimo = 1
        └─> Botón "Seleccionar ubicación destino"
              └─> Abre segundo modal "Seleccionar ubicación"
                    ├─ Campo de búsqueda (filtra sobre el endpoint de slots destino)
                    ├─ Lista de slots disponibles (excluye el slot de origen)
                    │     Cada slot muestra: código, denominación, nave, pasillo, altura, profundidad
                    └─> Al seleccionar un slot
                          └─> Ejecuta el traslado (POST — ver sección 6)
                                ├─ Éxito → cierra ambos modales + toast de éxito + recarga tabla
                                └─ Error → toast de error (el modal permanece abierto)
```

---

## 6. API de traslado (POST)

```
POST api/v1/sga/location/slots/{slot_id}/stock/transfer
```

`{slot_id}` es el **`slot_id`** del elemento de la tabla (slot origen).

**Body (JSON o FormData):**
```json
{
  "article_id": 19,      // article_id del elemento de la tabla
  "quantity": 10,        // cantidad introducida por el usuario (número decimal)
  "to_slot_id": 14       // id del slot seleccionado en el picker
}
```

**Respuesta exitosa:** HTTP 200/201 → mostrar mensaje "Traslado realizado" y recargar la tabla.  
**Error:** mostrar el mensaje de error devuelto por la API.

---

## 7. Slot picker — detalle del filtro de búsqueda

El buscador del picker envía la búsqueda como parámetro `&search=` al endpoint correspondiente (Caso B o Caso C). El debounce recomendado es **≥ 300 ms** antes de lanzar la petición.

El slot de **origen debe excluirse** de la lista resultante filtrando por `slot.id !== originSlotId` en cliente (la API puede no filtrarlo).

---

## 8. Resumen de endpoints

| Acción | Método | URL |
|--------|--------|-----|
| Listar stock | GET | `api/v1/sga/location/slots/stock/list?isList=true&include_quarantine=true&include_returns=true&...` |
| Slots libres (caso B) | GET | `api/v1/sga/location/slots/free?paginate=15&warehouse_id={id}` |
| Slots devolución (caso C) | GET | `api/v1/sga/location/slots/dependency/return/paginated?paginate=15&warehouse_id={id}` |
| Ejecutar traslado | POST | `api/v1/sga/location/slots/{slot_id}/stock/transfer` |

---

## 9. Estados de UI a gestionar

| Estado | Descripción |
|--------|-------------|
| Cargando tabla | Spinner / skeleton mientras se carga la lista |
| Sin resultados | Mensaje vacío si la lista está vacía |
| Cargando slots picker | Spinner mientras se obtienen los slots destino |
| Sin slots disponibles | Mensaje en el picker si no hay slots |
| Procesando traslado | Deshabilitar botones y mostrar spinner durante el POST |
| Éxito | Toast/snackbar verde + cierre de modales + recarga de tabla |
| Error API | Toast/snackbar rojo con el mensaje de error |
