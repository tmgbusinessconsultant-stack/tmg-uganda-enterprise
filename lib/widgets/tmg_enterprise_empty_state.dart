import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
class TmgEnterpriseEmptyState extends StatelessWidget {
  final IconData icon; final String title; final String subtitle; final String? actionLabel; final VoidCallback? onAction;
  const TmgEnterpriseEmptyState({super.key, required this.icon, required this.title, required this.subtitle, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) {
    return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Card(margin: const EdgeInsets.all(20), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28), child: Column(mainAxisSize: MainAxisSize.min, children: [Container(width: 52, height: 52, decoration: BoxDecoration(color: TmgColors.primaryNavy.withOpacity(0.08), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: TmgColors.primaryNavy, size: 26)), const SizedBox(height: 14), Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: TmgColors.primaryNavy)), const SizedBox(height: 6), Text(subtitle, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.4)), if (actionLabel != null && onAction != null) ...[const SizedBox(height: 18), FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, minimumSize: const Size(160, 44)), onPressed: onAction, icon: const Icon(Icons.add, size: 18), label: Text(actionLabel!))]])))));
  }
}