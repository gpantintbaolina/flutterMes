import 'package:flutter/material.dart';

/// Monospace-style badge for slot codes (e.g. `A-01-01`).
class SlotBadge extends StatelessWidget {
  final String code;
  final IconData icon;
  final Color? color;
  const SlotBadge({
    super.key,
    required this.code,
    this.icon = Icons.location_on_outlined,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.withValues(alpha: 0.35), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 4),
          Text(
            code,
            style: TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: c,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact badge for article SKUs.
class SkuBadge extends StatelessWidget {
  final String sku;
  const SkuBadge({super.key, required this.sku});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.tertiary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Text(
        sku,
        style: TextStyle(
          fontFamily: 'monospace',
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
          color: c,
        ),
      ),
    );
  }
}

/// Small "x/y" counter pill used on slot/article cards.
class CountPill extends StatelessWidget {
  final int reported;
  final int total;
  final String label;
  const CountPill({
    super.key,
    required this.reported,
    required this.total,
    this.label = 'contados',
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final complete = total > 0 && reported >= total;
    final color = total == 0
        ? cs.outline
        : complete
            ? Colors.green.shade700
            : cs.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (complete) ...[
            Icon(Icons.check, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            '$reported/$total $label',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Encontrado" chip rendered on unexpected entries.
class UnexpectedChip extends StatelessWidget {
  const UnexpectedChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.amber.shade100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.amber.shade400),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.bolt, size: 11, color: Colors.brown),
          SizedBox(width: 3),
          Text('Encontrado',
              style: TextStyle(
                fontSize: 10,
                color: Colors.brown,
                fontWeight: FontWeight.w700,
              )),
        ],
      ),
    );
  }
}

/// Section title used inside layouts.
class SectionTitle extends StatelessWidget {
  final String title;
  final String? trailing;
  final IconData? icon;
  const SectionTitle({
    super.key,
    required this.title,
    this.trailing,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: cs.primary),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w700,
                color: cs.primary,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: cs.outline,
              ),
            ),
        ],
      ),
    );
  }
}

/// Empty state placeholder used in layouts and inside slot/article cards.
class InventoryEmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? hint;
  const InventoryEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: cs.outline.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: cs.outline),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Stock-actual badge rendered under each preloaded row in informed mode.
class StockBadge extends StatelessWidget {
  final double quantity;
  const StockBadge({super.key, required this.quantity});

  String _format(double q) =>
      q == q.truncateToDouble() ? q.toInt().toString() : q.toString();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inventory_outlined, size: 11, color: cs.outline),
          const SizedBox(width: 3),
          Text(
            'Stock: ${_format(quantity)}',
            style: TextStyle(
              fontSize: 10.5,
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
