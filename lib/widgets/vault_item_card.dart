import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/vault_item.dart';
import '../theme/vaultek_colors.dart';
import 'glass_card.dart';
import 'glitch_effect.dart';
import 'hover_scale.dart';

class VaultItemCard extends StatefulWidget {
  final VaultItem item;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  const VaultItemCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onMenu,
  });

  @override
  State<VaultItemCard> createState() => _VaultItemCardState();
}

class _VaultItemCardState extends State<VaultItemCard> {
  final GlobalKey<GlitchEffectState> _glitchKey =
      GlobalKey<GlitchEffectState>();

  static const Map<String, IconData> _tipoIcone = {
    'Password': Icons.password,
    'Carta': Icons.credit_card,
    'PIN/PUK': Icons.pin_outlined,
    'Software': Icons.apps,
  };

  static const double _breakpoint = 560;
  static const double _landscapeHeight = 150;

  IconData get _iconaTipo =>
      _tipoIcone[widget.item.tipo] ?? Icons.vpn_key_outlined;

  void _handleTap() async {
    _glitchKey.currentState?.fire();
    await Future.delayed(const Duration(milliseconds: 250));
    if (mounted) widget.onTap();
  }

  Widget _buildHeaderImage() {
    final path = widget.item.immaginePath;
    final file = path != null ? File(path) : null;
    final hasImage = file != null && file.existsSync();

    if (hasImage) {
      return Image.file(
        file,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _fallbackHeader(),
      );
    }
    return _fallbackHeader();
  }

  Widget _fallbackHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A3A55), Color(0xFF2A2A40)],
        ),
      ),
      child: Center(
        child: Icon(
          _iconaTipo,
          size: 40,
          color: Colors.white.withOpacity(0.7),
        ),
      ),
    );
  }

  Widget _overlayMenu() {
    return Positioned(
      top: 6,
      right: 6,
      child: Material(
        color: Colors.black.withOpacity(0.35),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: widget.onMenu,
          child: const Padding(
            padding: EdgeInsets.all(6),
            child: Icon(Icons.more_vert, color: Colors.white, size: 18),
          ),
        ),
      ),
    );
  }

  Widget _badgeTipo() {
    final isDark = context.isDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.2)
            : Colors.white.withOpacity(0.65),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark
              ? Colors.white.withOpacity(0.25)
              : const Color(0xFF1E1E2C).withOpacity(0.12),
        ),
      ),
      child: Text(
        widget.item.tipo,
        style: TextStyle(
          color: context.cText,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget? _scadenzaWidget() {
    final dataScadenza = widget.item.dataScadenza;
    if (dataScadenza == null || dataScadenza.isEmpty) return null;
    DateTime? scadenza;
    try {
      scadenza = DateTime.parse(dataScadenza);
    } catch (_) {
      return null;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = scadenza.difference(today).inDays;

    Color colore;
    IconData icona;
    String label;
    final fmt = DateFormat('dd/MM/yyyy');

    if (diff < 0) {
      colore = Colors.redAccent;
      icona = Icons.warning_amber_rounded;
      label = 'Scaduta il ${fmt.format(scadenza)}';
    } else if (diff <= 30) {
      colore = Colors.orangeAccent;
      icona = Icons.schedule;
      label = diff == 0
          ? 'Scade oggi'
          : 'Scade tra $diff giorn${diff == 1 ? 'o' : 'i'}';
    } else {
      colore = context.cTextSecondary;
      icona = Icons.calendar_today_outlined;
      label = 'Scade il ${fmt.format(scadenza)}';
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icona, size: 13, color: colore),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: TextStyle(color: colore, fontSize: 12),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }

  /// Riga titolo + scadenza a destra.
  /// La scadenza va a destra, così non aumenta l'altezza della card.
  Widget _buildTitleRow({
    required double titleFontSize,
    required bool isWide,
  }) {
    final scadenza = _scadenzaWidget();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: Text(
            widget.item.titolo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.cText,
              fontSize: titleFontSize,
              fontWeight: FontWeight.bold,
              height: 1.2,
            ),
          ),
        ),
        if (scadenza != null) ...[
          SizedBox(width: isWide ? 12 : 8),
          Flexible(flex: 2, child: scadenza),
        ],
      ],
    );
  }

  Widget _buildPortrait(double cardWidth) {
    // Immagine sempre ~16:9 a finestre piccole; sui fullscreen viene
    // limitata a 320 px di altezza per non dominare la viewport.
    final imageHeight = (cardWidth * 9 / 16).clamp(120.0, 320.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(18)),
          child: SizedBox(
            height: imageHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [_buildHeaderImage(), _overlayMenu()],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _badgeTipo(),
              const SizedBox(height: 6),
              _buildTitleRow(titleFontSize: 15, isWide: false),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLandscape(double cardWidth) {
    final imageWidth = (cardWidth * 0.38).clamp(200.0, 340.0);

    return SizedBox(
      height: _landscapeHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(18),
            ),
            child: SizedBox(
              width: imageWidth,
              child: Stack(
                fit: StackFit.expand,
                children: [_buildHeaderImage(), _overlayMenu()],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _badgeTipo(),
                  const SizedBox(height: 8),
                  _buildTitleRow(titleFontSize: 16, isWide: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlitchEffect(
      key: _glitchKey,
      child: HoverScale(
        child: GlassCard(
          opacity: 0.15,
          padding: 0,
          borderRadius: 18,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _handleTap,
              onLongPress: widget.onMenu,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= _breakpoint;
                  return isWide
                      ? _buildLandscape(constraints.maxWidth)
                      : _buildPortrait(constraints.maxWidth);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}