import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/vault_item.dart';
import '../services/auto_lock_service.dart';
import '../services/database_service.dart';
import '../services/settings_service.dart';
import '../services/vault_service.dart';
import '../theme/vaultek_colors.dart';
import '../widgets/app_background.dart';
import '../widgets/app_logo.dart';
import '../widgets/glass_card.dart';
import '../widgets/item_actions_sheet.dart';
import '../widgets/vault_item_card.dart';
import 'add_edit_item_screen.dart';
import 'item_detail_screen.dart';
import 'settings_screen.dart';
import 'unlock_screen.dart';

enum _SortMode { defaultOrder, type, expiry }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final VaultService _service = VaultService();
  List<VaultItem> _items = [];
  bool _loading = true;
  _SortMode _sortMode = _SortMode.defaultOrder;

  static const double _maxContentWidth = 900;

  @override
  void initState() {
    super.initState();
    _loadItems();
    _setupAutoLock();
    SettingsService.instance.autoLockMinutes.addListener(_setupAutoLock);
  }

  @override
  void dispose() {
    SettingsService.instance.autoLockMinutes.removeListener(_setupAutoLock);
    AutoLockService.instance.stop();
    super.dispose();
  }

  void _setupAutoLock() {
    final minutes = SettingsService.instance.autoLockMinutes.value;
    if (minutes <= 0) {
      AutoLockService.instance.stop();
      return;
    }
    AutoLockService.instance.start(
      timeout: Duration(minutes: minutes),
      onLock: _handleAutoLock,
    );
  }

  Future<void> _handleAutoLock() async {
    try {
      await DatabaseService.closeDatabase();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const UnlockScreen()),
      (route) => false,
    );
  }

  Future<void> _loadItems() async {
    setState(() => _loading = true);
    try {
      final items = await _service.getAll();
      if (mounted) {
        setState(() {
          _items = items;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore caricamento: $e')),
        );
      }
    }
  }

  List<VaultItem> get _displayedItems {
    final list = List<VaultItem>.from(_items);
    switch (_sortMode) {
      case _SortMode.defaultOrder:
        // Già ordinati dal DB (data_modifica DESC).
        break;
      case _SortMode.type:
        list.sort((a, b) {
          final t = a.tipo.toLowerCase().compareTo(b.tipo.toLowerCase());
          if (t != 0) return t;
          return a.titolo.toLowerCase().compareTo(b.titolo.toLowerCase());
        });
        break;
      case _SortMode.expiry:
        list.sort((a, b) {
          final aD = a.dataScadenza;
          final bD = b.dataScadenza;
          if (aD == null && bD == null) {
            return a.titolo.toLowerCase().compareTo(b.titolo.toLowerCase());
          }
          if (aD == null) return 1;
          if (bD == null) return -1;
          return aD.compareTo(bD);
        });
        break;
    }
    return list;
  }

  Future<void> _openAdd() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddEditItemScreen()),
    );
    if (result == true) await _loadItems();
  }

  Future<void> _openDetail(VaultItem item) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ItemDetailScreen(item: item)),
    );
    if (result == true) await _loadItems();
  }

  Future<void> _openEdit(VaultItem item) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddEditItemScreen(item: item)),
    );
    if (result == true) await _loadItems();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _lockVault() async {
    try {
      await DatabaseService.closeDatabase();
    } catch (e) {
      debugPrint('[DashboardScreen] Errore chiusura DB: $e');
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const UnlockScreen()),
      (route) => false,
    );
  }

  Future<void> _openMenu(VaultItem item) async {
    final action = await ItemActionsSheet.show(context, item);
    if (!mounted || action == null) return;

    switch (action) {
      case 'edit':
        await _openEdit(item);
        break;
      case 'copy_password':
        await _copyToClipboard(item.password!, 'Password copiata');
        break;
      case 'copy_codice':
        await _copyToClipboard(item.codice!, 'Codice copiato');
        break;
      case 'copy_username':
        await _copyToClipboard(item.username!, 'Username copiato');
        break;
      case 'copy_email':
        await _copyToClipboard(item.email!, 'Email copiata');
        break;
      case 'delete':
        await _confirmDelete(item);
        break;
    }
  }

  Future<void> _copyToClipboard(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(label),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.green.shade700,
      ),
    );
  }

  Future<void> _confirmDelete(VaultItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Eliminare elemento?',
          style: TextStyle(color: ctx.cText),
        ),
        content: Text(
          'L\'elemento "${item.titolo}" verrà eliminato definitivamente.',
          style: TextStyle(color: ctx.cTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Annulla',
              style: TextStyle(color: ctx.cTextSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Elimina',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || item.id == null) return;

    try {
      await _service.delete(item.id!);
      await _loadItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Elemento eliminato'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore eliminazione: $e')),
      );
    }
  }

  // ---------- Header ----------

  Widget _buildCountBadge() {
    final isDark = context.isDark;
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(isDark ? 0.18 : 0.65),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark
              ? Colors.white.withOpacity(0.28)
              : const Color(0xFF1E1E2C).withOpacity(0.12),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.15 : 0.06),
            blurRadius: 6,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Text(
        '${_items.length}',
        style: TextStyle(
          color: context.cText,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildSortDropdown() {
    final isDark = context.isDark;
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      height: 32,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(isDark ? 0.14 : 0.6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark
              ? Colors.white.withOpacity(0.22)
              : Colors.white.withOpacity(0.85),
        ),
      ),
      child: DropdownButton<_SortMode>(
        value: _sortMode,
        underline: const SizedBox.shrink(),
        isDense: true,
        dropdownColor: isDark ? const Color(0xFF2D2D44) : Colors.white,
        style: TextStyle(color: context.cText, fontSize: 13),
        icon: Icon(
          Icons.sort,
          color: context.cTextSecondary,
          size: 18,
        ),
        items: const [
          DropdownMenuItem(
            value: _SortMode.defaultOrder,
            child: Text('Predefinito'),
          ),
          DropdownMenuItem(
            value: _SortMode.type,
            child: Text('Tipo'),
          ),
          DropdownMenuItem(
            value: _SortMode.expiry,
            child: Text('Scadenza'),
          ),
        ],
        onChanged: (v) {
          if (v != null) setState(() => _sortMode = v);
        },
      ),
    );
  }

  Widget _headerIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: context.cTextSecondary),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const AppLogo(size: 80),
        const Spacer(),
        _buildCountBadge(),
        _buildSortDropdown(),
        _headerIconButton(
          icon: Icons.refresh,
          tooltip: 'Ricarica',
          onPressed: _loadItems,
        ),
        _headerIconButton(
          icon: Icons.settings_outlined,
          tooltip: 'Impostazioni',
          onPressed: _openSettings,
        ),
        _headerIconButton(
          icon: Icons.logout,
          tooltip: 'Esci',
          onPressed: _lockVault,
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SizedBox(
        width: 420,
        child: GlassCard(
          opacity: 0.25,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 64,
                color: context.cTextSecondary,
              ),
              const SizedBox(height: 20),
              Text(
                'La tua cassaforte è vuota',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: context.cText,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Premi il pulsante "+" per aggiungere il tuo primo elemento.',
                style: TextStyle(
                  fontSize: 14,
                  color: context.cTextSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    final items = _displayedItems;
    return ListView.separated(
      padding: const EdgeInsets.only(top: 8, bottom: 100),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, i) {
        final it = items[i];
        return VaultItemCard(
          item: it,
          onTap: () => _openDetail(it),
          onMenu: () => _openMenu(it),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _openAdd,
        backgroundColor: context.isDark
            ? Colors.white.withOpacity(0.25)
            : Colors.white.withOpacity(0.85),
        foregroundColor: context.cText,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.cBorder),
        ),
        child: const Icon(Icons.add),
      ),
      body: AppBackground(
        sideVignette: true,
        vignetteContentWidth: _maxContentWidth,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontal =
                  constraints.maxWidth >= 1000 ? 40.0 : 20.0;
              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontal,
                  vertical: 12,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: _maxContentWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _loading
                              ? Center(
                                  child: CircularProgressIndicator(
                                    color: context.cTextSecondary,
                                  ),
                                )
                              : _items.isEmpty
                                  ? _buildEmptyState()
                                  : _buildList(),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}