import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/vault_item.dart';
import '../services/paths_service.dart';
import '../services/vault_service.dart';
import '../theme/vaultek_colors.dart';
import '../widgets/glass_card.dart';

class AddEditItemScreen extends StatefulWidget {
  final VaultItem? item;

  const AddEditItemScreen({super.key, this.item});

  @override
  State<AddEditItemScreen> createState() => _AddEditItemScreenState();
}

class _AddEditItemScreenState extends State<AddEditItemScreen> {
  static const List<String> _tipi = ['Password', 'Carta', 'PIN/PUK', 'Software'];

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titoloController;
  late final TextEditingController _emailController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _codiceController;
  late final TextEditingController _urlController;
  late final TextEditingController _noteController;

  String _tipo = 'Password';
  String? _immaginePath;
  DateTime? _dataAcquisto;
  DateTime? _dataScadenza;
  bool _saving = false;

  bool get _isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _titoloController = TextEditingController(text: it?.titolo ?? '');
    _emailController = TextEditingController(text: it?.email ?? '');
    _usernameController = TextEditingController(text: it?.username ?? '');
    _passwordController = TextEditingController(text: it?.password ?? '');
    _codiceController = TextEditingController(text: it?.codice ?? '');
    _urlController = TextEditingController(text: it?.url ?? '');
    _noteController = TextEditingController(text: it?.noteExtra ?? '');
    _immaginePath = it?.immaginePath;

    if (it != null && _tipi.contains(it.tipo)) {
      _tipo = it.tipo;
    }
    _dataAcquisto = _parseDate(it?.dataAcquisto);
    _dataScadenza = _parseDate(it?.dataScadenza);
  }

  DateTime? _parseDate(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      return DateTime.parse(s);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _titoloController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _codiceController.dispose();
    _urlController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null || file.path == null) return;

    final sourcePath = file.path!;
    try {
      final savedPath = await PathsService.copyImageToVault(sourcePath);
      if (mounted) {
        setState(() => _immaginePath = savedPath);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore copia immagine: $e')),
        );
      }
    }
  }

  Future<void> _pickDate({required bool isAcquisto}) async {
    final initial = (isAcquisto ? _dataAcquisto : _dataScadenza) ??
        DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (ctx, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: context.isDark
              ? const ColorScheme.dark(
                  primary: Colors.white,
                  onPrimary: Colors.black87,
                  surface: Color(0xFF2D2D44),
                  onSurface: Colors.white,
                )
              : const ColorScheme.light(
                  primary: Color(0xFF3A5A8C),
                  onPrimary: Colors.white,
                  surface: Colors.white,
                  onSurface: Color(0xFF1E1E2C),
                ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (isAcquisto) {
        _dataAcquisto = picked;
      } else {
        _dataScadenza = picked;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final service = VaultService();
      final isoDate = DateFormat('yyyy-MM-dd');

      final item = VaultItem(
        id: widget.item?.id,
        tipo: _tipo,
        titolo: _titoloController.text.trim(),
        email: _emptyToNull(_emailController.text),
        username: _emptyToNull(_usernameController.text),
        password: _emptyToNull(_passwordController.text),
        codice: _emptyToNull(_codiceController.text),
        url: _emptyToNull(_urlController.text),
        immaginePath: _immaginePath,
        dataAcquisto:
            _dataAcquisto != null ? isoDate.format(_dataAcquisto!) : null,
        dataScadenza:
            _dataScadenza != null ? isoDate.format(_dataScadenza!) : null,
        noteExtra: _emptyToNull(_noteController.text),
      );

      if (_isEdit) {
        await service.update(item);
      } else {
        await service.insert(item);
      }

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore salvataggio: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _emptyToNull(String s) {
    final trimmed = s.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: context.cTextSecondary),
      filled: true,
      fillColor: context.cInputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );
  }

  Widget _dateField({
    required String label,
    required DateTime? value,
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) {
    final fmt = DateFormat('dd/MM/yyyy');
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: _inputDecoration(label).copyWith(
          suffixIcon: value != null
              ? IconButton(
                  icon: Icon(Icons.close, color: context.cTextMuted),
                  onPressed: onClear,
                )
              : Icon(Icons.calendar_today, color: context.cTextMuted),
        ),
        child: Text(
          value != null ? fmt.format(value) : 'Nessuna data',
          style: TextStyle(
            color: value != null ? context.cText : context.cTextMuted,
          ),
        ),
      ),
    );
  }

  Widget _imagePreview() {
    if (_immaginePath == null) {
      return Container(
        height: 120,
        decoration: BoxDecoration(
          color: context.cInputFill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            'Nessuna immagine',
            style: TextStyle(color: context.cTextMuted),
          ),
        ),
      );
    }
    final file = File(_immaginePath!);
    if (!file.existsSync()) {
      return Container(
        height: 120,
        decoration: BoxDecoration(
          color: context.cInputFill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            'File immagine non trovato',
            style: TextStyle(color: context.cTextMuted),
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.file(
        file,
        height: 120,
        width: double.infinity,
        fit: BoxFit.cover,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.cText,
        title: Text(_isEdit ? 'Modifica elemento' : 'Nuovo elemento'),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: context.cGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: GlassCard(
                  opacity: 0.18,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          value: _tipo,
                          dropdownColor: context.isDark
                              ? const Color(0xFF2D2D44)
                              : Colors.white,
                          style: TextStyle(color: context.cText),
                          decoration: _inputDecoration('Tipo'),
                          items: _tipi
                              .map((t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(
                                      t,
                                      style: TextStyle(color: context.cText),
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _tipo = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _titoloController,
                          style: TextStyle(color: context.cText),
                          decoration: _inputDecoration('Titolo *'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Il titolo è obbligatorio'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _emailController,
                          style: TextStyle(color: context.cText),
                          decoration: _inputDecoration('Email'),
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _usernameController,
                          style: TextStyle(color: context.cText),
                          decoration: _inputDecoration('Username'),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          style: TextStyle(color: context.cText),
                          decoration: _inputDecoration('Password'),
                          obscureText: true,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _codiceController,
                          style: TextStyle(color: context.cText),
                          decoration:
                              _inputDecoration('Codice / PIN / Seriale'),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _urlController,
                          style: TextStyle(color: context.cText),
                          decoration: _inputDecoration('URL'),
                          keyboardType: TextInputType.url,
                        ),
                        const SizedBox(height: 12),
                        _dateField(
                          label: 'Data acquisto',
                          value: _dataAcquisto,
                          onTap: () => _pickDate(isAcquisto: true),
                          onClear: () =>
                              setState(() => _dataAcquisto = null),
                        ),
                        const SizedBox(height: 12),
                        _dateField(
                          label: 'Data scadenza',
                          value: _dataScadenza,
                          onTap: () => _pickDate(isAcquisto: false),
                          onClear: () =>
                              setState(() => _dataScadenza = null),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _noteController,
                          style: TextStyle(color: context.cText),
                          decoration: _inputDecoration('Note extra'),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Immagine / Locandina',
                          style: TextStyle(
                            color: context.cTextSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _imagePreview(),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _pickImage,
                          icon: Icon(Icons.image_outlined,
                              color: context.cText),
                          label: Text(
                            _immaginePath == null
                                ? 'Seleziona immagine'
                                : 'Cambia immagine',
                            style: TextStyle(color: context.cText),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: context.cBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _saving ? null : _save,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: context.cAccent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: _saving
                                ? const CircularProgressIndicator(
                                    color: Colors.white)
                                : Text(
                                    _isEdit ? 'Aggiorna' : 'Salva',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}