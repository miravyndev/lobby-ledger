// Backup and export: a CSV of all transactions, CSV import, and a
// password-locked .llb file that carries every table.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../controller/ledger_controller.dart';
import '../data/models.dart';
import '../domain/backup_crypto.dart';
import '../domain/csv_codec.dart';
import '../platform/native_bridge.dart';
import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/page_frame.dart';

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool _busy = false;

  String _stamp() {
    final DateTime now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}';
  }

  Future<File> _writeExport(String name, String content) async {
    final Directory base = await getApplicationDocumentsDirectory();
    final Directory dir = Directory(p.join(base.path, 'exports'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final File file = File(p.join(dir.path, name));
    await file.writeAsString(content, flush: true);
    return file;
  }

  Future<String?> _askPassword(String title, {required bool confirm}) {
    return showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => _PasswordDialog(title: title, confirm: confirm),
    );
  }

  Future<String?> _askImportMode(int count) {
    final l10n = context.l10n;
    return showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceHigh,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          title: Text(l10n.importMode, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          content: Text(
            l10n.importModeMessage(count),
            style: const TextStyle(fontSize: 14, height: 1.7, color: AppColors.textSecondary),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.cancel, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('append'),
              child: Text(l10n.importAppend, style: TextStyle(fontWeight: FontWeight.w800, color: Theme.of(ctx).colorScheme.primary)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('replace'),
              child: Text(l10n.importReplace, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.negative)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _exportCsv() async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      final String csv = context.ledger.buildTransactionsCsv(
        accountName: (Account a) => localizedAccountName(l10n, a),
        categoryName: (Category c) => localizedCategoryName(l10n, c),
      );
      final File file = await _writeExport('lobby-ledger-${_stamp()}.csv', csv);
      final bool shared = await NativeBridge.shareFile(file.path, mime: 'text/csv', title: 'Lobby Ledger CSV');
      if (mounted) {
        AppSnack.show(context, shared ? l10n.exportReady : l10n.noShareTarget, error: !shared);
      }
    } catch (_) {
      if (mounted) {
        AppSnack.show(context, l10n.errorGeneric, error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _importCsv() async {
    final l10n = context.l10n;
    final String? path = await NativeBridge.pickFile();
    if (path == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      final String text = utf8.decode(await File(path).readAsBytes(), allowMalformed: true);
      final List<CsvTxRow> rows = parseTransactionsCsv(text);
      if (rows.isEmpty) {
        if (mounted) {
          AppSnack.show(context, l10n.importEmpty, error: true);
        }
        return;
      }
      if (!mounted) {
        return;
      }
      final String? mode = await _askImportMode(rows.length);
      if (mode == null || !mounted) {
        return;
      }
      final CsvImportResult result = await context.ledger.importCsvRows(rows, replace: mode == 'replace');
      if (mounted) {
        AppSnack.show(context, l10n.importDone(result.imported));
      }
    } catch (_) {
      if (mounted) {
        AppSnack.show(context, l10n.importFailed, error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _createEncrypted() async {
    final l10n = context.l10n;
    final String? password = await _askPassword(l10n.createEncrypted, confirm: true);
    if (password == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      final String json = context.ledger.buildBackupJson();
      final String envelope = BackupCrypto.encryptJson(json, password);
      final File file = await _writeExport('lobby-ledger-${_stamp()}.llb', envelope);
      final bool shared = await NativeBridge.shareFile(file.path, title: 'Lobby Ledger backup');
      if (mounted) {
        AppSnack.show(context, shared ? l10n.backupCreated : l10n.noShareTarget, error: !shared);
      }
    } catch (_) {
      if (mounted) {
        AppSnack.show(context, l10n.errorGeneric, error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _restoreEncrypted() async {
    final l10n = context.l10n;
    final String? path = await NativeBridge.pickFile();
    if (path == null || !mounted) {
      return;
    }
    final String? password = await _askPassword(l10n.restoreEncrypted, confirm: false);
    if (password == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      final String text = utf8.decode(await File(path).readAsBytes(), allowMalformed: true);
      String? json;
      try {
        json = BackupCrypto.decryptJson(text, password);
      } on BackupCryptoException {
        json = null;
      }
      if (json == null) {
        if (mounted) {
          AppSnack.show(context, l10n.wrongPasswordOrFile, error: true);
        }
        return;
      }
      int count = 0;
      try {
        count = parseBackupJson(json).transactions.length;
      } on FormatException {
        if (mounted) {
          AppSnack.show(context, l10n.wrongPasswordOrFile, error: true);
        }
        return;
      }
      if (!mounted) {
        return;
      }
      final bool ok = await showConfirmDialog(
        context,
        title: l10n.restoreEncrypted,
        message: l10n.restoreWarning(count),
        confirmLabel: l10n.restore,
        cancelLabel: l10n.cancel,
        destructive: true,
      );
      if (!ok || !mounted) {
        return;
      }
      final int restored = await context.ledger.restoreBackupJson(json);
      if (mounted) {
        AppSnack.show(context, l10n.importDone(restored));
      }
    } catch (_) {
      if (mounted) {
        AppSnack.show(context, l10n.importFailed, error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;

    return PageFrame(
      title: l10n.backup,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          if (_busy)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: <Widget>[
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: accent)),
                  const SizedBox(width: 10),
                  Text(l10n.working, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                ],
              ),
            ),
          _action(
            context,
            icon: Icons.file_upload_rounded,
            color: accent,
            title: l10n.exportCsv,
            subtitle: l10n.exportCsvDesc,
            onTap: _busy ? null : _exportCsv,
          ),
          _action(
            context,
            icon: Icons.file_download_rounded,
            color: const Color(0xFF60A5FA),
            title: l10n.importCsv,
            subtitle: l10n.importCsvDesc,
            onTap: _busy ? null : _importCsv,
          ),
          _action(
            context,
            icon: Icons.lock_rounded,
            color: const Color(0xFF34D399),
            title: l10n.createEncrypted,
            subtitle: l10n.encryptedBackupDesc,
            onTap: _busy ? null : _createEncrypted,
          ),
          _action(
            context,
            icon: Icons.restore_rounded,
            color: const Color(0xFFF472B6),
            title: l10n.restoreEncrypted,
            subtitle: l10n.restoreDesc,
            onTap: _busy ? null : _restoreEncrypted,
          ),
          const SizedBox(height: 8),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.cloud_off_rounded, size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.offlineNoteTitle,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.offlineNoteBody,
                  style: const TextStyle(fontSize: 12, height: 1.8, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.csvHelp,
                  style: const TextStyle(fontSize: 11, height: 1.8, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          onTap: onTap,
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withAlpha(34),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color.withAlpha(70)),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(subtitle, style: const TextStyle(fontSize: 12, height: 1.6, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.title, required this.confirm});

  final String title;
  final bool confirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final TextEditingController _first = TextEditingController();
  final TextEditingController _second = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = context.l10n;
    final String a = _first.text;
    final String b = _second.text;
    if (a.length < 4) {
      setState(() => _error = l10n.passwordTooShort);
      return;
    }
    if (widget.confirm && a != b) {
      setState(() => _error = l10n.passwordMismatch);
      return;
    }
    Navigator.of(context).pop(a);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;
    InputDecoration deco(String hint) {
      return InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        filled: true,
        fillColor: Colors.white.withAlpha(12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent, width: 1.5)),
      );
    }

    return AlertDialog(
      backgroundColor: AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.passwordHint, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          TextField(
            controller: _first,
            autofocus: true,
            obscureText: true,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            decoration: deco(l10n.password),
          ),
          if (widget.confirm) ...<Widget>[
            const SizedBox(height: 10),
            TextField(
              controller: _second,
              obscureText: true,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              decoration: deco(l10n.passwordAgain),
              onSubmitted: (_) => _submit(),
            ),
          ],
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.negative)),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(l10n.confirm, style: TextStyle(fontWeight: FontWeight.w800, color: accent)),
        ),
      ],
    );
  }
}
