import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/vault_item.dart';
import '../services/vault_service.dart';
import '../theme/vaultek_colors.dart';
import '../widgets/glitch_effect.dart';
import '../widgets/glass_card.dart';
import '../widgets/secret_field.dart';
import 'add_edit_item_screen.dart';

class ItemDetailScreen extends StatefulWidget {
  final VaultItem item;

  const ItemDetailScreen({super.key, required this.item});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late VaultItem _item;
  final GlobalKey<GlitchEffectState> _bannerGlitchKey =
      GlobalKey<GlitchEffectState>();

  static const Map<String, IconData> _tipoIcone = {
    'Password': Icons.password,
    'Carta': Icons.credit_card,
    'PIN/PUK': Icons.pin_outlined,
    'Software': Icons.apps,
  };

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bannerGlitchKey.currentState?.fire();
    });
  }

  IconData get _iconaTipo => _tipoIcone[_item.tipo] ?? Icons.vpn_key_outlined;

  bool _hasValue(String? s) => s != null && s.trim().isNotEmpty;

  // ---------- Azioni ----------

  Future<void> _editItem() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddEditItemScreen(item: _item)),
    );
    if (result != true || !mounted) return;

    // Ricarica l'item aggiornato dal DB per riflettere i cambi nella UI.
    try {
      final all = await VaultService().getAll();
      final updated = all.firstWhere(
        (e) => e.id == _item.id,
        orElse: () => _item,
      );
      if (mounted) setState(() => _item = updated);
    } catch (_) {
      // Se fallisce la ricarica, manteniamo l'item corrente: nessun crash.
    }
  }

  Future<void> _launchUrl(String raw) async {
    String normalized = raw.trim();
    if (!normalized.contains('://')) {
      normalized = 'https://$normalized';
    }
    final uri = Uri.tryParse(normalized);
    if (uri == null) {
      _showError('URL non valido');
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) _showError('Impossibile aprire l\'URL');
    } catch (e) {
      if (mounted) _showError('Errore apertura URL: $e');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.redAccent,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ---------- Banner ----------

  Widget _fallbackBanner() {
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
          size: 96,
          color: Colors.white.withOpacity(0.55),
        ),
      ),
    );
  }

  Widget _buildBanner() {
    final path = _item.immaginePath;
    final file = path != null ? File(path) : null;
    final hasImage = file != null && file.existsSync();

    return SizedBox(
      height: 280,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fallbackBanner(),
            )
          else
            _fallbackBanner(),
          // Overlay scura in alto: leggibilità AppBar trasparente.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 110,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black54, Colors.transparent],
                ),
              ),
            ),
          ),
          // Overlay in basso: sfuma verso il gradiente di sfondo (theme-aware).
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 100,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    context.isDark
                        ? const Color(0xFF1E1E2C)
                        : const Color(0xFFF2F5FA),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Badge tipo e scadenza ----------

  Widget _badgeTipo() {
    final isDark = context.isDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
        _item.tipo,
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
    if (_item.dataScadenza == null || _item.dataScadenza!.isEmpty) return null;
    DateTime? scadenza;
    try {
      scadenza = DateTime.parse(_item.dataScadenza!);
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
        Icon(icona, size: 14, color: colore),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: TextStyle(color: colore, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // ---------- URL ----------

  Widget _urlField() {
    final urlColor = context.isDark
        ? Colors.lightBlueAccent
        : const Color(0xFF1F5FA8);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.link,
              color: context.cTextTertiary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'URL',
                  style: TextStyle(
                    color: context.cTextTertiary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: InkWell(
                    onTap: () => _launchUrl(_item.url!),
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        _item.url!,
                        style: TextStyle(
                          color: urlColor,
                          fontSize: 15,
                          decoration: TextDecoration.underline,
                          decorationColor: urlColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Date ----------

  Widget _dateRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: context.cTextTertiary, size: 20),
          const SizedBox(width: 12),
          Text(
            '$label: ',
            style: TextStyle(
              color: context.cTextTertiary,
              fontSize: 13,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? context.cText,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Color? _scadenzaColorFor(String iso) {
    try {
      final d = DateTime.parse(iso);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final diff = d.difference(today).inDays;
      if (diff < 0) return Colors.redAccent;
      if (diff <= 30) return Colors.orangeAccent;
      return null;
    } catch (_) {
      return null;
    }
  }

  Widget _dateSection() {
    final fmt = DateFormat('dd/MM/yyyy');
    final hasAcquisto = _hasValue(_item.dataAcquisto);
    final hasScadenza = _hasValue(_item.dataScadenza);
    if (!hasAcquisto && !hasScadenza) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasAcquisto)
            _dateRow(
              icon: Icons.shopping_bag_outlined,
              label: 'Acquisto',
              value: _formatIso(_item.dataAcquisto!, fmt),
            ),
          if (hasScadenza)
            _dateRow(
              icon: Icons.event_outlined,
              label: 'Scadenza',
              value: _formatIso(_item.dataScadenza!, fmt),
              valueColor: _scadenzaColorFor(_item.dataScadenza!),
            ),
        ],
      ),
    );
  }

  String _formatIso(String iso, DateFormat fmt) {
    try {
      return fmt.format(DateTime.parse(iso));
    } catch (_) {
      return iso;
    }
  }

  // ---------- Note ----------

  Widget _noteSection() {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.notes, color: context.cTextTertiary, size: 18),
              const SizedBox(width: 8),
              Text(
                'Note',
                style: TextStyle(
                  color: context.cTextTertiary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.cInputFill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _item.noteExtra!,
              style: TextStyle(
                color: context.cTextSecondary,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Card contenuto ----------

  Widget _buildContentCard() {
    final scadenza = _scadenzaWidget();

    return GlassCard(
      opacity: 0.18,
      padding: 24,
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _badgeTipo(),
              const Spacer(),
              if (scadenza != null) Flexible(child: scadenza),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _item.titolo,
            style: TextStyle(
              color: context.cText,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 16),
          Divider(color: context.cDivider),
          const SizedBox(height: 4),
          if (_hasValue(_item.email))
            SecretField(
              icon: Icons.mail_outline,
              label: 'Email',
              value: _item.email!,
            ),
          if (_hasValue(_item.username))
            SecretField(
              icon: Icons.person_outline,
              label: 'Username',
              value: _item.username!,
            ),
          if (_hasValue(_item.password))
            SecretField(
              icon: Icons.lock_outline,
              label: 'Password',
              value: _item.password!,
            ),
          if (_hasValue(_item.codice))
            SecretField(
              icon: Icons.pin_outlined,
              label: 'Codice / PIN / Seriale',
              value: _item.codice!,
            ),
          if (_hasValue(_item.url)) _urlField(),
          if (_hasValue(_item.dataAcquisto) ||
              _hasValue(_item.dataScadenza))
            _dateSection(),
          if (_hasValue(_item.noteExtra)) _noteSection(),
        ],
      ),
    );
  }

  // ---------- Pulsante modifica ----------

  Widget _buildEditButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: _editItem,
        icon: const Icon(Icons.edit_outlined, color: Colors.white),
        label: const Text(
          'Modifica',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: context.cAccent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.cText,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.cText),
          tooltip: 'Indietro',
          // pop(true): la Dashboard ricarica sempre la lista al ritorno.
          onPressed: () => Navigator.of(context).pop(true),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.edit_outlined, color: context.cText),
            tooltip: 'Modifica',
            onPressed: _editItem,
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(gradient: context.cGradient),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlitchEffect(
                key: _bannerGlitchKey,
                child: _buildBanner(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildContentCard(),
                        const SizedBox(height: 20),
                        _buildEditButton(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}