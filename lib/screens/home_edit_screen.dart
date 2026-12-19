import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';

/// Reorder or hide the Home cards. Changes apply only on "Хадгалах".
class HomeEditScreen extends StatefulWidget {
  const HomeEditScreen({super.key});

  @override
  State<HomeEditScreen> createState() => _HomeEditScreenState();
}

class _HomeEditScreenState extends State<HomeEditScreen> {
  late List<HomeSection> _order;
  late Set<HomeSection> _hidden;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    _order = List.of(state.sectionOrder);
    _hidden = Set.of(state.hiddenSections);
  }

  void _save() {
    final state = AppScope.read(context);
    state.update(
      () => state
        ..sectionOrder = _order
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
              'Чирж байрлалыг өөрчилнө. Нүдний тэмдгээр харуулах эсвэл нуух.',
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
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Болих'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      child: const Text('Хадгалах'),
                    ),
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
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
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
                  child: Icon(Icons.drag_indicator, color: AppColors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
