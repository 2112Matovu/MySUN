import 'package:flutter/material.dart';

/// A quiet identity surface for role-specific campus workspaces.
class CampusIdentityPanel extends StatelessWidget {
  const CampusIdentityPanel(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.icon});
  final String title;
  final String subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(24)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(color: scheme.onSecondaryContainer)),
          const SizedBox(height: 8),
          Text(subtitle,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSecondaryContainer)),
        ])),
        const SizedBox(width: 16),
        Icon(icon, color: scheme.onSecondaryContainer, size: 28),
      ]),
    );
  }
}
