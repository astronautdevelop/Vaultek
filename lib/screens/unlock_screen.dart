import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/database_service.dart';
import '../services/paths_service.dart';
import '../services/profile_service.dart';
import '../services/rate_limit_service.dart';
import '../services/security_service.dart';
import '../services/totp_service.dart';
import '../theme/vaultek_colors.dart';
import '../widgets/app_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/glitch_effect.dart';
import 'dashboard_screen.dart';

class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key});

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _nameController = TextEditingController();
  final _otpController = TextEditingController();

  final GlobalKey<GlitchEffectState> _glitchKey =
      GlobalKey<GlitchEffectState>();

  Profile? _profile;
  String? _pendingAvatarPath;

  bool _ready = false;
  bool _isLoading = false;
  bool _isFirstTime = true;
  bool _totpEnabled = false;
  String? _lastError;

  Duration _cooldown = Duration.zero;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final profile = await ProfileService.load();
      final dbExists = await PathsService.databaseExists();
      final encrypted = await PathsService.isDatabaseEncrypted();
      final totpEnabled = await TotpService.isTotpEnabled();

      final firstTime = (profile == null) || !dbExists;

      if (profile != null && !dbExists) {
        _nameController.text = profile.displayName;
        _pendingAvatarPath = profile.avatarPath;
      }

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _isFirstTime = firstTime;
        _totpEnabled = totpEnabled && !firstTime;
        if (dbExists && !encrypted) {
          _lastError =
              'ATTENZIONE: il database esistente non è cifrato. '
              'Ricrea la Master Password.';
        } else {
          _lastError = null;
        }
        _ready = true;
      });

      final persisted = await RateLimitService.cooldownRemaining();
      if (persisted > Duration.zero) {
        _startCooldownFrom(persisted);
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _glitchKey.currentState?.fire();
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[UnlockScreen] Init error: $e');
      }
      if (!mounted) return;
      setState(() {
        _ready = true;
        _isFirstTime = true;
      });
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _passwordController.dispose();
    _confirmController.dispose();
    _nameController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  // ---------- Cooldown panel ----------

  void _startCooldownFrom(Duration d) {
    _cooldownTimer?.cancel();
    if (!mounted) return;
    if (d <= Duration.zero) {
      setState(() => _cooldown = Duration.zero);
      return;
    }
    setState(() => _cooldown = d);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final next = _cooldown - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        t.cancel();
        _cooldownTimer = null;
        setState(() => _cooldown = Duration.zero);
      } else {
        setState(() => _cooldown = next);
      }
    });
  }

  String _formatCooldown(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildCooldownPanel() {
    if (_cooldown <= Duration.zero) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.redAccent.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.redAccent.withOpacity(0.6),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.redAccent.withOpacity(0.25),
                blurRadius: 12,
                spreadRadius: 0,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_clock,
                  color: Colors.redAccent, size: 20),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Troppi tentativi falliti',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Riprova tra ${_formatCooldown(_cooldown)}',
                    style: TextStyle(
                      color: Colors.redAccent.withOpacity(0.85),
                      fontSize: 12,
                      fontFeatures: const [
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Avatar / Name ----------

  Future<void> _pickAvatar() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null || file.path == null) return;

    try {
      final savedPath = await PathsService.copyImageToVault(file.path!);
      if (mounted) setState(() => _pendingAvatarPath = savedPath);
    } catch (e) {
      if (mounted) _showMessage('Errore copia immagine', isError: true);
    }
  }

  Future<void> _createVault() async {
    final name = _nameController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    if (name.isEmpty) {
      _showMessage('Inserisci un nome per il profilo', isError: true);
      return;
    }
    if (password.length < 12) {
      _showMessage(
          'La Master Password deve essere di almeno 12 caratteri',
          isError: true);
      return;
    }
    if (_passwordStrength(password) < 2) {
      _showMessage(
          'La password è troppo debole: usa maiuscole, minuscole, cifre e simboli',
          isError: true);
      return;
    }
    if (password != confirm) {
      _showMessage('Le due password non coincidono', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _lastError = null;
    });

    try {
      final key = await SecurityService.deriveKey(password);
      final db = await DatabaseService.getDatabase(key);

      await db.insert('Settings', {'key': 'initialized', 'value': 'true'});
      await db.insert('Settings', {'key': 'profile_name', 'value': name});
      if (_pendingAvatarPath != null) {
        await db.insert(
          'Settings',
          {'key': 'profile_avatar', 'value': _pendingAvatarPath!},
        );
      }

      final newProfile =
          Profile(displayName: name, avatarPath: _pendingAvatarPath);
      await ProfileService.save(newProfile);
      _profile = newProfile;

      _glitchKey.currentState?.fire();
      await Future.delayed(const Duration(milliseconds: 350));

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[UnlockScreen] Creazione fallita: $e');
      }
      _glitchKey.currentState?.fire();
      if (mounted) {
        setState(() => _lastError = 'Errore durante la creazione');
        _showMessage('Errore durante la creazione', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _unlock() async {
    if (_cooldown > Duration.zero) {
      await RateLimitService.recordFailure();
      final d = await RateLimitService.cooldownRemaining();
      _startCooldownFrom(d > Duration.zero ? d : const Duration(seconds: 30));
      return;
    }

    final persistedCooldown = await RateLimitService.cooldownRemaining();
    if (persistedCooldown > Duration.zero) {
      _startCooldownFrom(persistedCooldown);
      return;
    }

    final password = _passwordController.text;
    if (password.isEmpty) {
      _showMessage('Inserisci la Master Password', isError: true);
      return;
    }

    if (_totpEnabled) {
      final otpCode = _otpController.text.trim();
      if (otpCode.isEmpty) {
        _showMessage('Inserisci il codice OTP o un codice di recupero',
            isError: true);
        return;
      }

      final secret = await TotpService.getSecret();
      if (secret == null) {
        _showMessage('Errore: segreto OTP non trovato', isError: true);
        return;
      }

      final validTotp = TotpService.verifyCode(secret, otpCode);
      if (!validTotp) {
        final validRecovery =
            await TotpService.verifyRecoveryCode(otpCode);
        if (!validRecovery) {
          await RateLimitService.recordFailure();
          final d = await RateLimitService.cooldownRemaining();
          if (d > Duration.zero) {
            _startCooldownFrom(d);
          } else {
            _showMessage('Codice OTP non valido o scaduto', isError: true);
          }
          return;
        }
      }
    }

    setState(() {
      _isLoading = true;
      _lastError = null;
    });

    try {
      final key = await SecurityService.deriveKey(password);
      await DatabaseService.getDatabase(key);
      await RateLimitService.recordSuccess();

      _glitchKey.currentState?.fire();
      await Future.delayed(const Duration(milliseconds: 350));

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[UnlockScreen] Sblocco fallito: $e');
      }
      await RateLimitService.recordFailure();
      _glitchKey.currentState?.fire();

      final d = await RateLimitService.cooldownRemaining();
      if (d > Duration.zero) {
        _startCooldownFrom(d);
        if (mounted) setState(() => _lastError = null);
      } else if (mounted) {
        const msg = 'Password errata. Riprova.';
        setState(() => _lastError = msg);
        _showMessage(msg, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showOtpLostHelp() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Codice OTP perso'),
        content: const Text(
          'Usa uno degli 8 codici di recupero che ti sono stati mostrati '
          'quando hai attivato l\'OTP. Incollalo nel campo "Codice OTP o '
          'recupero" al posto del codice a 6 cifre.\n\n'
          'Ogni codice è monouso: dopo l\'uso viene invalidato.\n\n'
          'Se non li hai più, l\'unico modo per rientrare è il Reset '
          'Cassaforte: perderai tutti i dati.',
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

  Future<void> _resetVault() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reset Cassaforte',
            style: TextStyle(color: ctx.cText)),
        content: Text(
          'Questa azione eliminerà database, salt, profilo e configurazione OTP.\n'
          'Tutti i dati salvati andranno persi.\n\nContinuare?',
          style: TextStyle(color: ctx.cTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Annulla',
                style: TextStyle(color: ctx.cTextSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina',
                style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await DatabaseService.closeDatabase();
    await PathsService.deleteAll();
    await TotpService.disableTotp();
    await RateLimitService.reset();
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    _cooldown = Duration.zero;
    _passwordController.clear();
    _confirmController.clear();
    _nameController.clear();
    _otpController.clear();
    _pendingAvatarPath = null;
    _profile = null;
    _totpEnabled = false;
    await _init();
    if (mounted) _showMessage('Cassaforte azzerata.', isError: false);
  }

  void _showMessage(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        duration: Duration(seconds: isError ? 5 : 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  int _passwordStrength(String p) {
    if (p.length < 12) return 0;
    int classes = 0;
    if (p.contains(RegExp(r'[A-Z]'))) classes++;
    if (p.contains(RegExp(r'[a-z]'))) classes++;
    if (p.contains(RegExp(r'[0-9]'))) classes++;
    if (p.contains(RegExp(r'[^A-Za-z0-9]'))) classes++;
    if (p.length >= 16 && classes >= 3) return 3;
    if (classes >= 3) return 2;
    return 1;
  }

  Color _strengthColor(int s) {
    switch (s) {
      case 3:
        return Colors.green;
      case 2:
        return Colors.amber;
      default:
        return Colors.redAccent;
    }
  }

  String _strengthLabel(int s) {
    switch (s) {
      case 3:
        return 'Forte';
      case 2:
        return 'Media';
      case 1:
        return 'Debole';
      default:
        return 'Troppo corta';
    }
  }

  Widget _buildAvatar() {
    final path = _isFirstTime ? _pendingAvatarPath : _profile?.avatarPath;
    final hasImage = path != null && File(path).existsSync();

    return GestureDetector(
      onTap: _isFirstTime && !_isLoading ? _pickAvatar : null,
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.10),
              border: Border.all(color: context.cBorder, width: 2),
            ),
            child: ClipOval(
              child: hasImage
                  ? Image.file(File(path!), fit: BoxFit.cover)
                  : Icon(
                      Icons.person,
                      size: 60,
                      color: context.cTextMuted.withOpacity(0.6),
                    ),
            ),
          ),
          if (_isFirstTime)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.cAccent.withOpacity(0.85),
                border: Border.all(color: context.cBorder, width: 1),
              ),
              child: const Icon(Icons.camera_alt,
                  size: 18, color: Colors.white),
            ),
        ],
      ),
    );
  }

  Widget _buildNameArea() {
    if (!_isFirstTime) {
      return Text(
        _profile?.displayName.isNotEmpty == true
            ? _profile!.displayName
            : 'Utente',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: context.cText,
        ),
        textAlign: TextAlign.center,
      );
    }
    return TextField(
      controller: _nameController,
      enabled: !_isLoading,
      textAlign: TextAlign.center,
      style: TextStyle(color: context.cText, fontSize: 18),
      decoration: InputDecoration(
        hintText: 'Il tuo nome',
        hintStyle: TextStyle(color: context.cTextMuted),
        filled: true,
        fillColor: context.cInputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    bool obscure = true,
    ValueChanged<String>? onSubmitted,
    ValueChanged<String>? onChanged,
    Widget? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      enabled: !_isLoading,
      style: TextStyle(color: context.cText),
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: context.cTextSecondary),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: context.cInputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildPasswordStrength(String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    final s = _passwordStrength(value);
    final c = _strengthColor(s);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (s + 1) / 4,
              minHeight: 4,
              backgroundColor: context.cDivider,
              valueColor: AlwaysStoppedAnimation(c),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Robustezza: ${_strengthLabel(s)}',
            style: TextStyle(color: c, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isLoading
            ? null
            : (_isFirstTime ? _createVault : _unlock),
        style: ElevatedButton.styleFrom(
          backgroundColor: context.cAccent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : Text(
                _isFirstTime ? 'Crea Cassaforte' : 'Sblocca',
                style: const TextStyle(fontSize: 18, color: Colors.white),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: 420,
              child: !_ready
                  ? SizedBox(
                      height: 200,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: context.cTextSecondary,
                        ),
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GlitchEffect(
                          key: _glitchKey,
                          child: GlassCard(
                            opacity: 0.18,
                            padding: 28,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment:
                                  CrossAxisAlignment.stretch,
                              children: [
                                Center(child: _buildAvatar()),
                                const SizedBox(height: 20),
                                Center(child: _buildNameArea()),
                                const SizedBox(height: 8),
                                Text(
                                  _isFirstTime
                                      ? 'Crea la tua Master Password (min. 12 caratteri)'
                                      : 'Inserisci la Master Password',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.cTextTertiary,
                                  ),
                                ),
                                if (_lastError != null) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    _lastError!,
                                    style: const TextStyle(
                                      color: Colors.orangeAccent,
                                      fontSize: 12,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                                const SizedBox(height: 24),
                                StatefulBuilder(
                                  builder: (ctx, setLocal) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _buildTextField(
                                          controller:
                                              _passwordController,
                                          label: 'Master Password',
                                          onSubmitted:
                                              _isFirstTime
                                                  ? null
                                                  : (_) => _unlock(),
                                          onChanged: _isFirstTime
                                              ? (_) => setLocal(() {})
                                              : null,
                                        ),
                                        if (_isFirstTime)
                                          _buildPasswordStrength(
                                              _passwordController.text),
                                      ],
                                    );
                                  },
                                ),
                                if (_isFirstTime) ...[
                                  const SizedBox(height: 12),
                                  _buildTextField(
                                    controller: _confirmController,
                                    label: 'Conferma password',
                                    onSubmitted: (_) => _createVault(),
                                  ),
                                ],
                                if (!_isFirstTime && _totpEnabled) ...[
                                  const SizedBox(height: 12),
                                  _buildTextField(
                                    controller: _otpController,
                                    label: 'Codice OTP o recupero',
                                    obscure: false,
                                    onSubmitted: (_) => _unlock(),
                                    suffixIcon: const Tooltip(
                                      message:
                                          'Puoi inserire qui anche uno degli 8 codici di recupero forniti al setup dell\'OTP.',
                                      child: Padding(
                                        padding: EdgeInsets.only(right: 8),
                                        child: Icon(
                                          Icons.info_outline,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 20),
                                _buildActionButton(),
                                if (!_isFirstTime && _totpEnabled) ...[
                                  const SizedBox(height: 4),
                                  TextButton.icon(
                                    onPressed:
                                        _isLoading ? null : _showOtpLostHelp,
                                    icon: Icon(
                                      Icons.help_outline,
                                      size: 16,
                                      color: context.cTextMuted,
                                    ),
                                    label: Text(
                                      'Codice OTP perso?',
                                      style: TextStyle(
                                        color: context.cTextMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 4),
                                TextButton(
                                  onPressed:
                                      _isLoading ? null : _resetVault,
                                  child: Text(
                                    'Reset Cassaforte',
                                    style: TextStyle(
                                      color: context.cTextMuted
                                          .withOpacity(0.7),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _buildCooldownPanel(),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}