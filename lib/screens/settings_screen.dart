import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/database_service.dart';
import '../services/paths_service.dart';
import '../services/settings_service.dart';
import '../services/totp_service.dart';
import '../theme/vaultek_colors.dart';
import '../widgets/app_background.dart';
import '../widgets/glass_card.dart';
import 'unlock_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _exporting = false;
  bool _totpEnabled = false;
  bool _totpLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTotpStatus();
  }

  Future<void> _loadTotpStatus() async {
    final enabled = await TotpService.isTotpEnabled();
    if (mounted) {
      setState(() {
        _totpEnabled = enabled;
        _totpLoading = false;
      });
    }
  }

  // ---------- BACKUP CIFRATO ----------

  Future<void> _exportAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup cifrato'),
        content: const Text(
          'Verrà salvata una copia cifrata del tuo archivio. '
          'Per ripristinarla servirà la stessa Master Password.\n\n'
          'Il file NON contiene dati in chiaro.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salva backup'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _exporting = true);
    try {
      await DatabaseService.checkpoint();
      final dbPath = await PathsService.getDatabasePath();
      final dbFile = File(dbPath);
      if (!await dbFile.exists()) {
        if (!mounted) return;
        _showSnack('Nessun database da esportare.', isError: true);
        return;
      }

      final ts = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final defaultName = 'vaultek_backup_$ts.db';

      final bytes = await dbFile.readAsBytes();
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Salva backup cifrato',
        fileName: defaultName,
        bytes: bytes,
        mimeType: 'application/octet-stream',
      );
      if (uri == null) return;
      if (!mounted) return;
      _showSnack('Backup salvato: ${uri.toFilePath()}', isError: false);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Errore backup: $e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  // ---------- RIPRISTINO DA BACKUP ----------

  Future<void> _restoreBackup() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Seleziona backup .db',
      type: FileType.custom,
      allowedExtensions: ['db'],
    );
    if (files.isEmpty || files.first.path == null) return;

    final sourcePath = files.first.path!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ripristinare il backup?'),
        content: const Text(
          'Il database attuale verrà SOSTITUITO dal backup selezionato. '
          'Tutti i dati non presenti nel backup andranno persi.\n\n'
          'L\'app verrà bloccata e dovrai reinserire la Master Password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Ripristina',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await DatabaseService.closeDatabase();
      final dbPath = await PathsService.getDatabasePath();
      await File(sourcePath).copy(dbPath);

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const UnlockScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack('Errore ripristino: $e', isError: true);
    }
  }

  void _showSnack(String msg, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.redAccent : Colors.green.shade700,
        duration: Duration(seconds: isError ? 5 : 4),
      ),
    );
  }

  // ---------- TOTP ----------

  Future<void> _toggleTotp(bool enable) async {
    if (!enable) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Disattivare OTP?'),
          content: const Text(
            'Senza OTP l\'accesso sarà protetto solo dalla Master Password.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Disattiva',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        ),
      );
      if (confirm != true) return;

      await TotpService.disableTotp();
      if (mounted) {
        setState(() => _totpEnabled = false);
        _showSnack('OTP disattivato.', isError: false);
      }
      return;
    }

    final secret = TotpService.generateSecret();
    final recoveryCodes = TotpService.generateRecoveryCodes();
    final accountName = 'utente';

    final uri = TotpService.buildOtpAuthUri(
      secret: secret,
      accountName: accountName,
    );

    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _TotpSetupDialog(
        secret: secret,
        otpAuthUri: uri,
      ),
    );

    if (verified != true) return;

    await TotpService.enableTotp(
      secret: secret,
      recoveryCodes: recoveryCodes,
    );

    if (!mounted) return;
    setState(() => _totpEnabled = true);
    await _showRecoveryCodes(recoveryCodes);
  }

  Future<void> _regenerateRecoveryCodes() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rigenerare i codici di recupero?'),
        content: const Text(
          'I codici precedenti verranno invalidati e non saranno più '
          'utilizzabili. Assicurati di salvare i nuovi codici in un '
          'luogo sicuro prima di chiudere il prossimo dialogo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rigenera'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final codes = await TotpService.regenerateRecoveryCodes();
      if (!mounted) return;
      await _showRecoveryCodes(codes);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Errore rigenerazione: $e', isError: true);
    }
  }

  Future<void> _showRecoveryCodes(List<String> codes) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Codici di recupero'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Conserva questi codici in un luogo sicuro.\n'
                'Ogni codice può essere usato una sola volta se perdi l\'authenticator.',
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  codes.join('\n'),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Ho capito'),
          ),
        ],
      ),
    );
  }

  // ---------- UI ----------

  Widget _sectionTitle(String title, {Color? color}) {
    return Text(
      title,
      style: TextStyle(
        color: color ?? context.cText,
        fontSize: 16,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _toggleRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(icon, color: context.cTextSecondary, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: context.cText,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: context.cTextTertiary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _colorSwatch({
    required int index,
    required bool enabled,
    required bool selected,
  }) {
    final gradient = VaultekColors.darkColorGradients[index];
    final name = VaultekColors.darkColorNames[index];
    return Tooltip(
      message: enabled ? name : 'Non disponibile in modalità chiara',
      child: Opacity(
        opacity: enabled ? 1.0 : 0.35,
        child: GestureDetector(
          onTap: enabled
              ? () => SettingsService.instance
                  .setBackgroundStyleIndex(index)
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: gradient,
                  border: Border.all(
                    color: selected
                        ? Colors.white
                        : context.cBorder,
                    width: selected ? 3 : 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.25),
                      blurRadius: 8,
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: selected
                    ? const Icon(
                        Icons.check,
                        size: 20,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                name,
                style: TextStyle(
                  fontSize: 11,
                  color: enabled
                      ? context.cTextSecondary
                      : context.cTextMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppearanceCard() {
    return GlassCard(
      opacity: 0.18,
      padding: 20,
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('Aspetto'),
          const SizedBox(height: 12),
          ValueListenableBuilder<bool>(
            valueListenable:
                SettingsService.instance.animatedBackgroundEnabled,
            builder: (_, v, __) => _toggleRow(
              icon: Icons.auto_awesome,
              title: 'Sfondo Animato',
              subtitle: v
                  ? 'Griglia flick attiva'
                  : 'Sfondo pulito (nessuna animazione)',
              value: v,
              onChanged: (nv) =>
                  SettingsService.instance.setAnimatedBackground(nv),
            ),
          ),
          Divider(color: context.cDivider),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: SettingsService.instance.themeMode,
            builder: (_, m, __) {
              final isDarkTheme = m == ThemeMode.dark;
              return _toggleRow(
                icon: isDarkTheme ? Icons.dark_mode : Icons.light_mode,
                title: 'Modalità Dark',
                subtitle: isDarkTheme ? 'Tema scuro' : 'Tema chiaro',
                value: isDarkTheme,
                onChanged: (v) => SettingsService.instance.setThemeMode(
                  v ? ThemeMode.dark : ThemeMode.light,
                ),
              );
            },
          ),
          Divider(color: context.cDivider),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(Icons.palette_outlined,
                    color: context.cTextSecondary, size: 22),
                const SizedBox(width: 12),
                Text(
                  'Colore di sfondo',
                  style: TextStyle(
                    color: context.cText,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: SettingsService.instance.themeMode,
            builder: (_, mode, __) {
              final isLight = mode == ThemeMode.light;
              final enabled = !isLight;
              final reason = isLight
                  ? 'Non disponibile in modalità chiara.'
                  : 'Scegli il colore della palette scura dell\'app.';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reason,
                    style: TextStyle(
                      color: context.cTextTertiary,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ValueListenableBuilder<int>(
                    valueListenable:
                        SettingsService.instance.backgroundStyleIndex,
                    builder: (_, currentIndex, __) {
                      return Wrap(
                        spacing: 14,
                        runSpacing: 12,
                        children: [
                          for (int i = 0;
                              i < VaultekColors.darkColorGradients.length;
                              i++)
                            _colorSwatch(
                              index: i,
                              enabled: enabled,
                              selected: currentIndex == i,
                            ),
                        ],
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityCard() {
    return GlassCard(
      opacity: 0.18,
      padding: 20,
      borderRadius: 16,
      borderOverride: Colors.amber,
      glowColor: Colors.amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_outline,
                  color: Colors.amber, size: 20),
              const SizedBox(width: 8),
              _sectionTitle('Sicurezza', color: Colors.amber),
            ],
          ),
          const SizedBox(height: 12),
          if (_totpLoading)
            const Center(child: CircularProgressIndicator())
          else
            _toggleRow(
              icon: Icons.security,
              title: 'Accesso con OTP',
              subtitle: _totpEnabled
                  ? 'Richiesto dopo la Master Password'
                  : 'Aggiungi un secondo fattore (TOTP)',
              value: _totpEnabled,
              onChanged: _toggleTotp,
            ),
          if (_totpEnabled) ...[
            Divider(color: context.cDivider),
            Row(
              children: [
                Icon(Icons.vpn_key_outlined,
                    color: context.cTextSecondary, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Codici di recupero',
                        style: TextStyle(
                          color: context.cText,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Rigenera gli 8 codici monouso per l\'accesso di emergenza',
                        style: TextStyle(
                          color: context.cTextTertiary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _regenerateRecoveryCodes,
                  child: const Text('Rigenera'),
                ),
              ],
            ),
          ],
          Divider(color: context.cDivider),
          Row(
            children: [
              Icon(Icons.timer_outlined,
                  color: context.cTextSecondary, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Blocco automatico',
                      style: TextStyle(
                        color: context.cText,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Blocca l\'app dopo N minuti di inattività',
                      style: TextStyle(
                        color: context.cTextTertiary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder<int>(
                valueListenable: SettingsService.instance.autoLockMinutes,
                builder: (_, minutes, __) {
                  return DropdownButton<int>(
                    value: minutes,
                    dropdownColor: context.isDark
                        ? const Color(0xFF2D2D44)
                        : Colors.white,
                    style: TextStyle(color: context.cText, fontSize: 14),
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('Mai')),
                      DropdownMenuItem(value: 1, child: Text('1 min')),
                      DropdownMenuItem(value: 5, child: Text('5 min')),
                      DropdownMenuItem(value: 10, child: Text('10 min')),
                      DropdownMenuItem(value: 15, child: Text('15 min')),
                      DropdownMenuItem(value: 30, child: Text('30 min')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        SettingsService.instance.setAutoLockMinutes(v);
                      }
                    },
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDataCard() {
    return GlassCard(
      opacity: 0.18,
      padding: 20,
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('Dati'),
          const SizedBox(height: 12),
          Text(
            'Salva una copia cifrata del tuo archivio (file .db). '
            'Per ripristinarla servirà la stessa Master Password.',
            style: TextStyle(
              color: context.cTextTertiary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _exporting ? null : _exportAll,
            icon: _exporting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_outlined,
                    color: Colors.white),
            label: Text(
              _exporting ? 'Esportazione...' : 'Salva backup cifrato',
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.cAccent,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Divider(color: context.cDivider),
          const SizedBox(height: 8),
          Text(
            'Ripristina un archivio da un file di backup .db cifrato.',
            style: TextStyle(
              color: context.cTextTertiary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _restoreBackup,
            icon: Icon(
              Icons.restore,
              color: context.cTextSecondary,
            ),
            label: Text(
              'Ripristina da backup',
              style: TextStyle(color: context.cTextSecondary),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              side: BorderSide(color: context.cBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Divider(color: context.cDivider),
          const SizedBox(height: 8),
          Text(
            'Carica/aggiorna l\'archivio da un altro dispositivo.',
            style: TextStyle(
              color: context.cTextTertiary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: null,
            icon: Icon(
              Icons.devices,
              color: context.cTextMuted,
            ),
            label: Text(
              'Importa da un altro dispositivo',
              style: TextStyle(color: context.cTextMuted),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              side: BorderSide(color: context.cBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Disponibile in una fase successiva.',
            style: TextStyle(
              color: context.cTextMuted,
              fontSize: 11,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.cText,
        title: Text(
          'Impostazioni',
          style: TextStyle(color: context.cText),
        ),
      ),
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildAppearanceCard(),
                    const SizedBox(height: 16),
                    _buildSecurityCard(),
                    const SizedBox(height: 16),
                    _buildDataCard(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TotpSetupDialog extends StatefulWidget {
  final String secret;
  final String otpAuthUri;

  const _TotpSetupDialog({
    required this.secret,
    required this.otpAuthUri,
  });

  @override
  State<_TotpSetupDialog> createState() => _TotpSetupDialogState();
}

class _TotpSetupDialogState extends State<_TotpSetupDialog> {
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _verify() {
    final code = _codeController.text.trim();
    if (code.isEmpty) return;
    final ok = TotpService.verifyCode(widget.secret, code);
    if (ok) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Codice non valido. Riprova.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Attiva OTP'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Scansiona il QR con Google Authenticator, Microsoft Authenticator o Authy.',
            ),
            const SizedBox(height: 16),
            Center(
              child: QrImageView(
                data: widget.otpAuthUri,
                version: QrVersions.auto,
                size: 200,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Oppure inserisci manualmente la chiave:',
              style: TextStyle(color: context.cTextTertiary, fontSize: 12),
            ),
            const SizedBox(height: 4),
            SelectableText(
              widget.secret,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _codeController,
              decoration: const InputDecoration(
                labelText: 'Codice a 6 cifre',
                hintText: '000000',
              ),
              keyboardType: TextInputType.number,
              maxLength: 6,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annulla'),
        ),
        TextButton(
          onPressed: _verify,
          child: const Text('Verifica e attiva'),
        ),
      ],
    );
  }
}