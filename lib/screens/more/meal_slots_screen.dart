// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../app_scope.dart';
import '../../data/database.dart';
import '../../data/settings_data.dart';
import '../../strings.dart';
import '../../util/insets.dart';
import '../food/confirm_bar.dart';
import '../food/notice_state.dart';

enum _SlotMenu { rename, moveUp, moveDown, remove }

/// The meal slots in order, and the default meal by time of day (settings.html
/// frame 3). Every change is shown from the row read back.
class MealSlotsScreen extends StatefulWidget {
  const MealSlotsScreen({super.key});

  @override
  State<MealSlotsScreen> createState() => _MealSlotsScreenState();
}

class _MealSlotsScreenState extends State<MealSlotsScreen>
    with NoticeState<MealSlotsScreen> {
  Stream<List<MealSlotUse>>? _slots;
  Stream<List<MealSlotRule>>? _rules;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_slots == null) {
      final db = AppScope.of(context).db;
      _slots = db.watchMealSlotsWithUse();
      _rules = db.watchMealSlotRules();
    }
  }

  AppDatabase get _db => AppScope.of(context).db;

  void _say(String text) => showNotice(Notice(() => text));

  /// Runs a write. A refusal is said in plain words.
  Future<void> _try(Future<void> Function() write) async {
    try {
      await write();
    } on MealSlotRefused catch (e) {
      if (mounted) _say(S.mealSlotProblem(e.problem.name));
    } catch (_) {
      if (mounted) _say(S.mealSlotProblem(''));
    }
  }

  Future<void> _rename(MealSlot slot) async {
    final saved = await showModalBottomSheet<MealSlot>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NameSheet(
        title: S.mealSlotRenameTitle,
        initial: slot.name,
        save: (name) => _db.renameMealSlot(slot.id, name),
      ),
    );
    if (saved != null && mounted) _say(S.mealSlotRenamed(saved.name));
  }

  Future<void> _add() async {
    final saved = await showModalBottomSheet<MealSlot>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NameSheet(
        title: S.mealSlotAddTitle,
        initial: '',
        save: _db.addMealSlot,
      ),
    );
    if (saved != null && mounted) _say(S.mealSlotAdded(saved.name));
  }

  Future<void> _remove(MealSlot slot) => _try(() async {
    final removed = await _db.archiveMealSlot(slot.id);
    // Adding the name back makes a new slot, so Remove is a real loss: Undo
    // puts this slot back with its place and its time rules.
    if (mounted) {
      showNotice(
        Notice(
          () => S.mealSlotRemoved(slot.name),
          undo: () => _try(() => _db.restoreMealSlot(removed)),
          failed: S.mealSlotProblem(''),
        ),
      );
    }
  });

  /// Moves the slot at [from] to [to] (a position after the move).
  Future<void> _move(List<MealSlotUse> all, int from, int to) => _try(() async {
    if (to < 0 || to >= all.length || to == from) return;
    final ids = [for (final u in all) u.slot.id];
    ids.insert(to, ids.removeAt(from));
    await _db.reorderMealSlots(ids);
    if (mounted) _say(S.mealSlotMoved(all[from].slot.name, to + 1));
  });

  Future<void> _editRule(
    MealSlotRule? rule,
    List<MealSlotUse> slots,
    String Function(MealSlotRule) line,
  ) async {
    final saved = await showModalBottomSheet<MealSlotRule>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RuleSheet(
        rule: rule,
        slots: [for (final u in slots) u.slot],
        save: (minute, slotId) async {
          final rules = rule == null
              ? await _db.addMealSlotRule(minute, slotId)
              : await _db.changeMealSlotRule(
                  rule.startMinute,
                  newStartMinute: minute,
                  slotId: slotId,
                );
          return rules.firstWhere((r) => r.startMinute == minute);
        },
      ),
    );
    if (saved != null && mounted) {
      final names = {for (final u in slots) u.slot.id: u.slot.name};
      _say(S.mealRuleSaved(S.mealRuleLine(saved.startMinute, names[saved.slotId] ?? '')));
    }
  }

  Future<void> _removeRule(MealSlotRule rule, String line) => _try(() async {
    await _db.removeMealSlotRule(rule.startMinute);
    if (mounted) _say(S.mealRuleRemoved(line));
  });

  @override
  Widget build(BuildContext context) {
    final n = notice;
    return Scaffold(
      appBar: AppBar(title: const Text(S.mealSlotsTitle)),
      body: SafeArea(
        child: ContentWidth(
          child: Column(
            children: [
              if (n != null)
                ConfirmBar(
                  message: n.message(),
                  onUndo: n.undo == null ? null : undoNotice,
                ),
              Expanded(
                child: StreamBuilder<List<MealSlotUse>>(
                  stream: _slots,
                  builder: (context, slotSnap) => StreamBuilder<List<MealSlotRule>>(
                    stream: _rules,
                    builder: (context, ruleSnap) {
                      if (slotSnap.hasError || ruleSnap.hasError) {
                        return const Center(
                          child: Text(S.mealSlotsLoadFailed),
                        );
                      }
                      final slots = slotSnap.data;
                      final rules = ruleSnap.data;
                      if (slots == null || rules == null) {
                        return const SizedBox.shrink();
                      }
                      return _list(context, slots, rules);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(
    BuildContext context,
    List<MealSlotUse> slots,
    List<MealSlotRule> rules,
  ) {
    final theme = Theme.of(context);
    final names = {for (final u in slots) u.slot.id: u.slot.name};
    String line(MealSlotRule r) =>
        S.mealRuleLine(r.startMinute, names[r.slotId] ?? '');
    return ReorderableListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      buildDefaultDragHandles: false,
      onReorderItem: (from, to) => _move(slots, from, to),
      header: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Semantics(
          header: true,
          child: Text(S.mealSlotsHeading, style: theme.textTheme.titleMedium),
        ),
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _add,
            child: const Text(S.mealSlotAdd),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(
                S.mealRulesHeading,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          for (final r in rules) _ruleRow(r, line(r), slots, line),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => _editRule(null, slots, line),
            child: const Text(S.mealRuleAdd),
          ),
          const SizedBox(height: 16),
        ],
      ),
      children: [
        for (var i = 0; i < slots.length; i++) _slotRow(slots, i),
      ],
    );
  }

  Widget _slotRow(List<MealSlotUse> all, int i) {
    final theme = Theme.of(context);
    final u = all[i];
    final slot = u.slot;
    return Row(
      key: ValueKey(slot.id),
      children: [
        ReorderableDragStartListener(
          index: i,
          child: Semantics(
            container: true,
            label: S.mealSlotDragSpoken(slot.name),
            excludeSemantics: true,
            child: const SizedBox(
              width: 48,
              height: 48,
              child: Icon(Icons.drag_handle),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(S.mealSlotUsed(u.meals), style: theme.textTheme.bodySmall),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () => _rename(slot),
                  child: const Text(S.mealSlotRename),
                ),
              ],
            ),
          ),
        ),
        PopupMenuButton<_SlotMenu>(
          tooltip: S.mealSlotMenuSpoken(slot.name),
          onSelected: (a) {
            switch (a) {
              case _SlotMenu.rename:
                _rename(slot);
              case _SlotMenu.moveUp:
                _move(all, i, i - 1);
              case _SlotMenu.moveDown:
                _move(all, i, i + 1);
              case _SlotMenu.remove:
                _remove(slot);
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: _SlotMenu.rename,
              child: Text(S.mealSlotRename),
            ),
            PopupMenuItem(
              value: _SlotMenu.moveUp,
              enabled: i > 0,
              child: const Text(S.moveUp),
            ),
            PopupMenuItem(
              value: _SlotMenu.moveDown,
              enabled: i < all.length - 1,
              child: const Text(S.moveDown),
            ),
            const PopupMenuItem(
              value: _SlotMenu.remove,
              child: Text(S.mealSlotRemove),
            ),
          ],
        ),
      ],
    );
  }

  Widget _ruleRow(
    MealSlotRule r,
    String text,
    List<MealSlotUse> slots,
    String Function(MealSlotRule) line,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text),
          Wrap(
            children: [
              Semantics(
                label: S.mealRuleChangeSpoken(text),
                button: true,
                excludeSemantics: true,
                child: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => _editRule(r, slots, line),
                  child: const Text(S.change),
                ),
              ),
              if (r.startMinute != 0)
                Semantics(
                  label: S.mealRuleRemoveSpoken(text),
                  button: true,
                  excludeSemantics: true,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => _removeRule(r, text),
                    child: const Text(S.mealRuleRemove),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A small sheet with one name field. The refusal is shown beside the field.
class _NameSheet extends StatefulWidget {
  const _NameSheet({
    required this.title,
    required this.initial,
    required this.save,
  });

  final String title;
  final String initial;
  final Future<MealSlot> Function(String name) save;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;
  var _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final row = await widget.save(_controller.text);
      if (mounted) Navigator.of(context).pop(row);
    } on MealSlotRefused catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = S.mealSlotProblem(e.problem.name);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = S.mealSlotProblem('');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + keyboardInset(context)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: S.mealSlotNameLabel,
                errorText: _error,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _saving ? null : _save,
              child: const Text(S.save),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small sheet for one default-time rule: when it starts and which slot.
class _RuleSheet extends StatefulWidget {
  const _RuleSheet({
    required this.rule,
    required this.slots,
    required this.save,
  });

  /// Null to add a time.
  final MealSlotRule? rule;
  final List<MealSlot> slots;
  final Future<MealSlotRule> Function(int minute, int slotId) save;

  @override
  State<_RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends State<_RuleSheet> {
  late int? _minute = widget.rule?.startMinute;
  late int _slotId = widget.rule?.slotId ?? widget.slots.first.id;
  String? _error;
  var _saving = false;

  /// The 12:00 am rule keeps its time.
  bool get _timeFixed => widget.rule?.startMinute == 0;

  Future<void> _pickTime() async {
    final m = _minute ?? 12 * 60;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (t != null && mounted) {
      setState(() {
        _minute = t.hour * 60 + t.minute;
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final minute = _minute;
    if (minute == null) {
      setState(() => _error = S.mealSlotProblem('badMinute'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final row = await widget.save(minute, _slotId);
      if (mounted) Navigator.of(context).pop(row);
    } on MealSlotRefused catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = S.mealSlotProblem(e.problem.name);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = S.mealSlotProblem('');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minute = _minute;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + keyboardInset(context)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                widget.rule == null
                    ? S.mealRuleAddTitle
                    : S.mealRuleChangeTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 12),
            Text(S.mealRuleTime, style: theme.textTheme.bodySmall),
            if (_timeFixed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(S.timeOfDay(0)),
              )
            else
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  alignment: Alignment.centerLeft,
                ),
                onPressed: _pickTime,
                child: Text(
                  minute == null ? S.mealRulePickTime : S.timeOfDay(minute),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 12),
            Text(S.mealRuleSlot, style: theme.textTheme.bodySmall),
            RadioGroup<int>(
              groupValue: _slotId,
              onChanged: (v) => setState(() => _slotId = v ?? _slotId),
              child: Column(
                children: [
                  for (final s in widget.slots)
                    RadioListTile<int>(
                      contentPadding: EdgeInsets.zero,
                      value: s.id,
                      title: Text(s.name),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _saving ? null : _save,
              child: const Text(S.save),
            ),
          ],
        ),
      ),
    );
  }
}
