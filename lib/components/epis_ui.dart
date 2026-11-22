/// Piezas visuales compartidas por las pantallas de EPIs (solicitud,
/// aprobación, asignación y solicitud grupal). Mismo estilo que los
/// formularios de SGA: tarjetas blancas con borde gris, campos tipo selector
/// que abren una hoja y chips de estado con color.
library;

import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';

export 'package:flutter_application_1/pages/epis_request_logic.dart'
    show EpisStatusKind, episStatusKindFromName;

({Color bg, Color fg, IconData icon}) episStatusStyle(EpisStatusKind k) {
  return switch (k) {
    EpisStatusKind.pending => (
        bg: Colors.amber.shade50,
        fg: Colors.amber.shade900,
        icon: Icons.hourglass_top_rounded
      ),
    EpisStatusKind.approved => (
        bg: Colors.blue.shade50,
        fg: Colors.blue.shade800,
        icon: Icons.thumb_up_alt_outlined
      ),
    EpisStatusKind.done => (
        bg: Colors.green.shade50,
        fg: Colors.green.shade800,
        icon: Icons.check_circle_outline
      ),
    EpisStatusKind.rejected => (
        bg: Colors.red.shade50,
        fg: Colors.red.shade700,
        icon: Icons.cancel_outlined
      ),
    EpisStatusKind.info => (
        bg: Colors.purple.shade50,
        fg: Colors.purple.shade700,
        icon: Icons.help_outline
      ),
  };
}

/// Chip de estado con icono y color según [kind] (o deducido de [label]).
class EpisStatusChip extends StatelessWidget {
  final String label;
  final EpisStatusKind? kind;

  const EpisStatusChip({super.key, required this.label, this.kind});

  @override
  Widget build(BuildContext context) {
    final s = episStatusStyle(kind ?? episStatusKindFromName(label));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: s.bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, size: 13, color: s.fg),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11.5, color: s.fg, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Chip pequeño de color libre (caducidad, firmas, tipo…).
class EpisTagChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;

  const EpisTagChip(
      {super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Icono + texto gris pequeño (metadatos de una tarjeta).
class EpisIconText extends StatelessWidget {
  final IconData icon;
  final String text;

  const EpisIconText({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.grey.shade600),
          const SizedBox(width: 3),
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
          ),
        ],
      );
}

/// Tarjeta de sección con cabecera (icono + título) y cuerpo.
class EpisSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Widget? trailing;

  const EpisSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
            child: Row(
              children: [
                Icon(icon, size: 20, color: primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w600)),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade200),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de un registro de listado (para `MesDataTablePage.itemBuilder`).
class EpisListCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? accent;

  const EpisListCard({super.key, required this.child, this.onTap, this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: accent == null
              ? null
              : BoxDecoration(
                  border: Border(left: BorderSide(color: accent!, width: 4))),
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ),
    );
  }
}

/// Campo tipo selector que abre una hoja (como los pickers de SGA).
class EpisPickerField extends StatelessWidget {
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final bool loading;
  final bool required;
  final String? helper;
  final Widget? leading;

  const EpisPickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.loading = false,
    this.required = false,
    this.helper,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          helperText: helper,
          enabled: enabled || loading,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          isDense: true,
          prefixIcon: leading == null
              ? null
              : Padding(padding: const EdgeInsets.all(6), child: leading),
          suffixIcon: loading
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : Icon(Icons.expand_more,
                  color: enabled ? null : Colors.grey.shade400),
        ),
        child: value == null
            ? const SizedBox(height: 18)
            : Text(value!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14)),
      ),
    );
  }
}

/// Aviso de color (naranja por defecto) con icono.
class EpisNotice extends StatelessWidget {
  final String text;
  final IconData icon;
  final MaterialColor color;

  const EpisNotice({
    super.key,
    required this.text,
    this.icon = Icons.warning_amber_rounded,
    this.color = Colors.orange,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.shade50,
          border: Border.all(color: color.shade200),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(icon, color: color.shade800),
            const SizedBox(width: 8),
            Expanded(
                child: Text(text, style: const TextStyle(fontSize: 12.5))),
          ],
        ),
      );
}

/// Cabecera estándar de una hoja inferior: icono, título, extra y cerrar.
class EpisSheetHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget? trailing;

  const EpisSheetHeader(
      {super.key, required this.title, required this.icon, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            if (trailing != null) trailing!,
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
}

/// Barra inferior fija de un formulario: error (si hay) + botón.
class EpisBottomBar extends StatelessWidget {
  final Widget child;
  final String? error;

  const EpisBottomBar({super.key, required this.child, this.error});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(error!,
                      style: TextStyle(
                          fontSize: 12.5, color: Colors.red.shade700)),
                ),
              child,
            ],
          ),
        ),
      );
}

/// Botón principal ancho (como el "Guardar" de las hojas de SGA).
class EpisPrimaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;
  final Color? color;

  const EpisPrimaryButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.loading = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: loading ? null : onPressed,
      icon: loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white))
          : Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color ?? Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.grey.shade300,
        minimumSize: const Size(double.infinity, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
