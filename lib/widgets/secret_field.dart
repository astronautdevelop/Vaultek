import 'package:flutter/material.dart';
import '../theme/vaultek_colors.dart';

class SecretField extends StatefulWidget {
  final IconData icon;
  final String label;
  final String value;

  const SecretField({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  State<SecretField> createState() => _SecretFieldState();
}

class _SecretFieldState extends State<SecretField> {
  bool _revealed = false;
  static const String _mask = '••••••••';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(widget.icon, color: context.cTextTertiary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.label,
                  style: TextStyle(
                    color: context.cTextTertiary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 120),
                  child: Text(
                    _revealed ? widget.value : _mask,
                    key: ValueKey(_revealed),
                    softWrap: true,
                    style: TextStyle(
                      color: context.cText,
                      fontSize: 15,
                      letterSpacing: _revealed ? 0 : 2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Listener(
            onPointerDown: (_) => setState(() => _revealed = true),
            onPointerUp: (_) => setState(() => _revealed = false),
            onPointerCancel: (_) => setState(() => _revealed = false),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  _revealed ? Icons.visibility : Icons.visibility_off,
                  color: context.cTextSecondary,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}