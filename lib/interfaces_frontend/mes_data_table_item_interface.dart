import 'package:flutter/material.dart';

/// Datos que [MesDataTablePage] entrega a un `itemBuilder` para pintar cada
/// registro con una UI propia, sin perder lo que ya hace la tabla
/// (carga, scroll infinito, recarga, `coloring`, `select` y `countItem`).
class MesDataTableItemInterface {
  /// Registro tal como viene del API (antes de `format`).
  final Map raw;

  /// Registro después de `format`. Es lo que recibe `onClick` y donde viven
  /// `#select` / `#amount`.
  final Map element;

  final int index;

  /// Color que usaría la tarjeta por defecto: el de `coloring` según el
  /// registro, o el de selección si `select` está activo.
  final Color color;

  /// Llama a `onClick(element)`. `null` si la tabla no tiene `onClick`.
  final VoidCallback? onTap;

  // ── select / selectHandler ──
  final bool selectable;
  final bool selected;

  /// Marca o desmarca y avisa a `selectHandler`. `null` si no hay `select`.
  final VoidCallback? toggleSelect;

  // ── countItem / countHandler ──
  final bool countable;
  final num amount;

  /// Suma o resta 1 a `#amount` (mínimo 0) y avisa a `countHandler`.
  /// `null` si no hay `countItem`.
  final VoidCallback? increment;
  final VoidCallback? decrement;

  const MesDataTableItemInterface({
    required this.raw,
    required this.element,
    required this.index,
    required this.color,
    this.onTap,
    this.selectable = false,
    this.selected = false,
    this.toggleSelect,
    this.countable = false,
    this.amount = 0,
    this.increment,
    this.decrement,
  });
}

/// Construye la UI de un registro de [MesDataTablePage].
typedef MesDataTableItemBuilder = Widget Function(
    BuildContext context, MesDataTableItemInterface item);
