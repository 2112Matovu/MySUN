import 'package:flutter/material.dart';

/// The temporary sun motif; a university badge can replace it later.
class SunMark extends StatelessWidget {
  const SunMark({super.key, this.icon = Icons.wb_sunny_rounded});
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
        child: Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.15))),
      child: Icon(icon, size: 40, color: scheme.onPrimaryContainer),
    ));
  }
}
