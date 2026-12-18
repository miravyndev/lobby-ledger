// Expense and income categories: name, icon and colour, editable and
// re-orderable by creation order.

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/page_frame.dart';

Future<bool?> showCategoryEditor(BuildContext context, {Category? existing, String initialKind = 'expense'}) {
  return showGlassSheet<bool>(
    context,
    (BuildContext ctx) => CategoryEditorSheet(existing: existing, initialKind: initialKind),
  );
}

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final List<Category> expense = ledger.categoriesOf('expense');
    final List<Category> income = ledger.categoriesOf('income');

    return PageFrame(
      title: l10n.categories,
      trailing: GlassIconButton(
        icon: Icons.add_rounded,
        tooltip: l10n.newCategory,
        onTap: () => showCategoryEditor(context),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          SectionTitle(
            title: l10n.expenseCategories,
            actionLabel: l10n.add,
            onAction: () => showCategoryEditor(context, initialKind: 'expense'),
          ),
          _categoryList(context, expense),
          SectionTitle(
            title: l10n.incomeCategories,
            actionLabel: l10n.add,
            onAction: () => showCategoryEditor(context, initialKind: 'income'),
          ),
          _categoryList(context, income),
        ],
      ),
    );
  }

  Widget _categoryList(BuildContext context, List<Category> list) {
    if (list.isEmpty) {
      return const SizedBox(height: 8);
    }
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: <Widget>[
          for (final Category c in list)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showCategoryEditor(context, existing: c),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: <Widget>[
                    IconBadge(icon: categoryIcon(c.iconKey), color: Color(c.color), size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        localizedCategoryName(context.l10n, c),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textMuted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CategoryEditorSheet extends StatefulWidget {
  const CategoryEditorSheet({super.key, this.existing, this.initialKind = 'expense'});

  final Category? existing;
  final String initialKind;

  @override
  State<CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<CategoryEditorSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  String _kind = 'expense';
  String _iconKey = 'other';
  int _color = 0xFFFFB547;
  bool _saving = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final Category? c = widget.existing;
    if (c != null) {
      _nameCtrl.text = localizedCategoryName(context.l10n, c);
      _kind = c.kind;
      _iconKey = c.iconKey;
      _color = c.color;
    } else {
      _kind = widget.initialKind;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final String name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      AppSnack.show(context, l10n.nameRequired, error: true);
      return;
    }
    final Category? existing = widget.existing;
    final String? oldKey = existing?.builtinKey;
    final bool keepBuiltin = oldKey != null &&
        existing != null &&
        _kind == existing.kind &&
        name == localizedCategoryName(l10n, existing);
    setState(() => _saving = true);
    try {
      await context.ledger.saveCategory(Category(
        id: existing?.id,
        name: name,
        builtinKey: keepBuiltin ? oldKey : null,
        kind: _kind,
        iconKey: _iconKey,
        color: _color,
        sortOrder: widget.existing?.sortOrder ?? 0,
        archived: widget.existing?.archived ?? false,
      ));
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        AppSnack.show(context, l10n.errorGeneric, error: true);
      }
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final Category? c = widget.existing;
    if (c?.id == null) {
      return;
    }
    if (context.ledger.categoryInUse(c!.id!)) {
      AppSnack.show(context, l10n.categoryInUse, error: true);
      return;
    }
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.deleteCategoryQuestion,
      message: l10n.deleteCategoryMessage,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await context.ledger.deleteCategory(c.id!);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;

    return SheetSurface(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.existing == null ? l10n.newCategory : l10n.editCategory,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                GlassIconButton(icon: Icons.close_rounded, size: 36, onTap: () => Navigator.of(context).pop()),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.categoryName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white.withAlpha(12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent, width: 1.5)),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.kind, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                ChoicePill(
                  label: l10n.expense,
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.negative,
                  selected: _kind == 'expense',
                  dense: true,
                  onTap: () => setState(() => _kind = 'expense'),
                ),
                ChoicePill(
                  label: l10n.income,
                  icon: Icons.arrow_upward_rounded,
                  color: AppColors.positive,
                  selected: _kind == 'income',
                  dense: true,
                  onTap: () => setState(() => _kind = 'income'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.icon, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String key in kCategoryIcons.keys)
                  PressScale(
                    onTap: () => setState(() => _iconKey = key),
                    child: IconBadge(
                      icon: categoryIcon(key),
                      color: _iconKey == key ? Color(_color) : AppColors.textSecondary,
                      size: 42,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.color, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final int c in kSwatchColors) _colorDot(c),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                if (widget.existing != null) ...<Widget>[
                  GlassIconButton(icon: Icons.delete_outline_rounded, color: AppColors.negative, onTap: _delete),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: PillButton(label: l10n.save, icon: Icons.check_rounded, expand: true, enabled: !_saving, onTap: _save),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorDot(int color) {
    final bool selected = _color == color;
    return GestureDetector(
      onTap: () => setState(() => _color = color),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Color(color),
          shape: BoxShape.circle,
          border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2.5),
          boxShadow: selected ? <BoxShadow>[BoxShadow(color: Color(color).withAlpha(120), blurRadius: 10)] : null,
        ),
        child: selected ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF10131A)) : null,
      ),
    );
  }
}
