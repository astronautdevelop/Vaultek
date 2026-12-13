import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/vault_item.dart';
import '../theme/vaultek_colors.dart';

class ItemActionsSheet extends StatelessWidget {
  final VaultItem item;

  const ItemActionsSheet({super.key, required this.item});

  static Future<String?> show(BuildContext context, VaultItem item) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.5),
      isScrollControlled: true,
      builder: (_) => ItemActionsSheet(item: item),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String action,
    Color? color,
  }) {
    final c = color ?? context.cText;
    return ListTile(
      onTap: () => Navigator.pop(context, action),
      leading: Icon(icon, color: c),
      title: Text(label, style: TextStyle(color: c, fontSize: 15)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPassword =
        item.password != null && item.password!.trim().isNotEmpty;
    final hasCodice = item.codice != null && item.codice!.trim().isNotEmpty;
    final hasUsername =
        item.username != null && item.username!.trim().isNotEmpty;
    final hasEmail = item.email != null && item.email!.trim().isNotEmpty;
    final isDark = context.isDark;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.only(top: 12, bottom: 16),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF2D2D44).withOpacity(0.85)
                : Colors.white.withOpacity(0.9),
            border: Border(
              top: BorderSide(color: context.cBorder, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withOpacity(0.3)
                        : Colors.black.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.titolo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.cText,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        item.tipo,
                        style: TextStyle(
                          color: context.cTextTertiary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Divider(color: context.cDivider),
                _tile(
                  context,
                  icon: Icons.edit_outlined,
                  label: 'Modifica',
                  action: 'edit',
                ),
                if (hasPassword)
                  _tile(
                    context,
                    icon: Icons.copy_outlined,
                    label: 'Copia password',
                    action: 'copy_password',
                  ),
                if (hasCodice)
                  _tile(
                    context,
                    icon: Icons.pin_outlined,
                    label: 'Copia codice',
                    action: 'copy_codice',
                  ),
                if (hasUsername)
                  _tile(
                    context,
                    icon: Icons.person_outline,
                    label: 'Copia username',
                    action: 'copy_username',
                  ),
                if (hasEmail)
                  _tile(
                    context,
                    icon: Icons.mail_outline,
                    label: 'Copia email',
                    action: 'copy_email',
                  ),
                Divider(color: context.cDivider),
                _tile(
                  context,
                  icon: Icons.delete_outline,
                  label: 'Elimina',
                  action: 'delete',
                  color: Colors.redAccent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}