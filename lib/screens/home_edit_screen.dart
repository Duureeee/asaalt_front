import 'package:flutter/material.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'home_screen.dart';

/// Reorder or hide the Home cards. Changes apply only on "Хадгалах".
class HomeEditScreen extends StatefulWidget {
  const HomeEditScreen({super.key});

  @override
  State<HomeEditScreen> createState() => _HomeEditScreenState();
}

class _HomeEditScreenState extends State<HomeEditScreen> {
  /// Only the cards the home screen can still show; the rest keep their
  /// saved place and visibility.
  late List<HomeSection> _order;
  late List<HomeSection> _fixed;
  late Set<HomeSection> _hidden;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    _order = state.sectionOrder.where(kEditableHomeSections.contains).toList();
    for (final s in kEditableHomeSections) {
      if (!_order.contains(s)) _order.add(s);
    }
    _fixed = state.sectionOrder
        .where((s) => !kEditableHomeSections.contains(s))
        .toList();
    _hidden = Set.of(state.hiddenSections);
  }

  void _save() {
    final state = AppScope.read(context);
    state.update(
      () => state
        ..sectionOrder = [..._order, ..._fixed]
        ..hiddenSections = _hidden,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Нүүрийг засах')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(28, 4, 28, 12),
            child: Text(
              'Нүүрний доод хэсгийн картууд. Чирж байрлалыг өөрчилнө, нүдний тэмдгээр харуулах эсвэл нуух.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ),
          Expanded(
            child: ReorderableListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              buildDefaultDragHandles: false,
              onReorderItem: (from, to) =>
                  setState(() => _order.insert(to, _order.removeAt(from))),
              children: [
                for (var i = 0; i < _order.length; i++) _row(_order[i], i),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: SoftButton(
                      label: 'Болих',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GradientButton(label: 'Хадгалах', onPressed: _save),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(HomeSection s, int index) {
    final hidden = _hidden.contains(s);
    return Padding(
      key: ValueKey(s),
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedOpacity(
        duration: kFast,
        opacity: hidden ? 0.55 : 1,
        child: Material(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(kRadius),
          child: Row(
            children: [
              IconButton(
                tooltip: hidden ? 'Харуулах' : 'Нуух',
                onPressed: () =>
                    setState(() => hidden ? _hidden.remove(s) : _hidden.add(s)),
                icon: Icon(
                  hidden ? LucideIcons.eyeOff : LucideIcons.eye,
                  color: hidden ? AppColors.muted : AppColors.accent,
                ),
              ),
              Expanded(
                child: Text(
                  s.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Icon(LucideIcons.gripVertical, color: AppColors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
