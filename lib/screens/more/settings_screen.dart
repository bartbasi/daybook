// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../../app_info.dart';
import '../../app_scope.dart';
import '../../data/export_import.dart';
import '../../data/health_data.dart';
import '../../data/settings_data.dart';
import '../../platform/backup_files.dart';
import '../../strings.dart';
import '../../util/dates.dart';
import '../../util/units.dart';
import '../food/confirm_bar.dart';
import '../food/notice_state.dart';
import 'health_privacy_screen.dart';
import 'meal_slots_screen.dart';

/// The most a backup may be, checked from the file's size before it is read.
const backupMaxBytes = 256 * 1024 * 1024;

enum _Choice { exportFirst, replace, cancel }

/// Units, meal slots, backup (export and import) and the optional health sync
/// (settings.html frames 2 to 5). Import is the one destructive action in the
/// app, so it asks once, with the file's facts, and offers Export first.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.onImported});

  /// Called after an import has replaced the data, so the shell can build
  /// every tab again from it. A tab's messages and their Undo, which point at
  /// rows the import replaced, go with the old tabs.
  final VoidCallback? onImported;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with NoticeState<SettingsScreen> {
  Stream<UnitSystem>? _units;
  Stream<HealthSettings>? _health;

  /// True from the first tap on Export or Import until it ends, so a second
  /// tap does nothing.
  var _locked = false;

  /// The words shown while the check or the write runs, or null.
  String? _working;

  var _healthBusy = false;

  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_units == null) {
      final scope = AppScope.of(context);
      _units = scope.db.watchUnits();
      _health = scope.db.watchHealthSettings();
      // What an interrupted pick left on the phone is thrown away.
      unawaited(scope.backup.tidy());
    }
  }

  void _say(String text) => showNotice(Notice(() => text));

  // Backup: export.

  /// Writes the zip through the phone's save dialog. Returns true when the
  /// dialog was used (saved or failed), so Export first can come back.
  Future<void> _export() async {
    if (_locked) return;
    setState(() {
      _locked = true;
      _working = S.exportPreparing;
    });
    try {
      await _exportNow();
    } finally {
      if (mounted) {
        setState(() {
          _locked = false;
          _working = null;
        });
      }
    }
  }

  Future<void> _exportNow() async {
    final scope = AppScope.of(context);
    final now = scope.clock();
    final Uint8List bytes;
    try {
      final made = await exportArchive(
        scope.db,
        now: DateTime.fromMillisecondsSinceEpoch(now.utcMs, isUtc: true),
        appVersion: appVersion,
      );
      bytes = made is Uint8List ? made : Uint8List.fromList(made);
    } catch (_) {
      // Before any dialog: there is no place to pick again.
      if (mounted) _say(S.exportBuildFailed);
      return;
    }
    final result = await scope.backup.save(exportFileName(now), bytes);
    if (!mounted) return;
    switch (result.outcome) {
      case SaveOutcome.saved:
        // Only a plain file name is named; a path or address never is.
        _say(
          result.where == null
              ? S.exportSavedPlain
              : S.exportSavedAs(result.where!),
        );
      case SaveOutcome.cancelled:
        break;
      case SaveOutcome.failed:
        _say(S.exportSaveFailed);
    }
  }

  // Backup: import. The order is exact: pick, size check (before the bytes
  // are read), checkExport, the one confirmation, then on "Replace all data"
  // end the rest and drop pending Undo messages, importArchive, and a message
  // built from the counts read back. Any failure leaves the data unchanged.

  Future<void> _import() async {
    if (_locked) return;
    setState(() => _locked = true);
    try {
      await _importNow();
    } finally {
      if (mounted) {
        setState(() {
          _locked = false;
          _working = null;
        });
      }
    }
  }

  Future<void> _importNow() async {
    final scope = AppScope.of(context);
    // The picker's copy of a big file takes a while, with the system picker
    // gone and no other words on screen.
    setState(() => _working = S.importReading);
    final picked = await scope.backup.pick(backupMaxBytes);
    if (!mounted) return;
    switch (picked) {
      case PickCancelled():
        return;
      case PickTooLarge():
        _say(S.importTooBig);
        return;
      case PickFailed():
        _say(S.importPickFailed);
        return;
      case Picked():
        break;
    }
    final file = picked;

    final ExportCheck check;
    try {
      check = await checkExport(file.bytes, maxBytes: backupMaxBytes);
    } on ImportException catch (e) {
      if (mounted) _say(S.importProblem(e.reason.name));
      return;
    } catch (_) {
      if (mounted) _say(S.importProblem(ImportProblem.failed.name));
      return;
    }
    if (!mounted) return;

    // The one confirmation. Export first comes back to it.
    while (true) {
      setState(() => _working = null);
      final DataCounts now;
      try {
        now = await currentDataCounts(scope.db);
      } catch (_) {
        if (mounted) _say(S.importCompareFailed);
        return;
      }
      if (!mounted) return;
      final choice = await _confirm(file.name, check, now);
      if (!mounted) return;
      if (choice == _Choice.exportFirst) {
        setState(() => _working = S.exportPreparing);
        await _exportNow();
        if (!mounted) return;
        continue;
      }
      if (choice != _Choice.replace) return;
      break;
    }

    setState(() => _working = S.importReplacing);
    // The rest timer and its alert hold a workout the import replaces, and
    // live above the tabs, so they end first. The tabs' own messages and
    // Undos go when the shell builds them again after the import.
    scope.restTimer?.skip();
    // Any Undo still showing or queued would act on the imported data.
    ScaffoldMessenger.of(context).clearSnackBars();
    clearNotice();
    try {
      // No health read may run while the data is replaced.
      Future<void> run() =>
          importArchive(scope.db, file.bytes, maxBytes: backupMaxBytes);
      final health = scope.health;
      await (health == null ? run() : health.holdingReads(run));
    } on ImportException catch (e) {
      if (mounted) _say(S.importProblem(e.reason.name));
      return;
    } catch (_) {
      if (mounted) _say(S.importProblem(ImportProblem.failed.name));
      return;
    }
    widget.onImported?.call();
    // From what is stored now, not from what the file said.
    try {
      final after = await currentDataCounts(scope.db);
      if (mounted) _say(S.importDone(_counts(after)));
    } catch (_) {
      if (mounted) _say(S.importDonePlain);
    }
  }

  static String _counts(DataCounts c) =>
      '${S.countMeals(c.meals)}, ${S.countWeighIns(c.weighIns)}, '
      '${S.countWorkouts(c.workouts)}, ${S.countCardio(c.cardioSessions)}';

  Future<_Choice?> _confirm(String name, ExportCheck check, DataCounts now) {
    final clock = AppScope.of(context).clock();
    final at = check.exportedAt;
    final made = at == null
        ? null
        : S.dateWithYear(
            localDateOf(at.millisecondsSinceEpoch, clock.offsetMinutes),
          );
    return showDialog<_Choice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(S.importConfirmTitle),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(S.importFacts(name, made, _counts(check.counts))),
            const SizedBox(height: 12),
            Text(S.importWillReplace(_counts(now))),
            const SizedBox(height: 12),
            const Text(S.importKeepCopy),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(context).pop(_Choice.exportFirst),
            child: const Text(S.importExportFirst),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(context).pop(_Choice.replace),
            child: const Text(S.importReplace),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(context).pop(_Choice.cancel),
            child: const Text(S.cancel),
          ),
        ],
      ),
    );
  }

  // Health.

  Future<void> _healthMaster(bool on) async {
    if (_locked || _healthBusy) return;
    final scope = AppScope.of(context);
    final health = scope.health;
    if (health == null) return;
    final db = scope.db;
    setState(() => _healthBusy = true);
    try {
      if (!on) {
        await health.turnOff();
        if (mounted) _say(S.healthOffDone);
        return;
      }
      final r = await health.turnOn();
      var text = _turnOnMessage(r);
      // A turn-on that ended before sync came on has no retry coming: say so
      // from the stored switch, not from the result.
      if (r.result == HealthResult.failed || r.result == HealthResult.off) {
        try {
          if (!(await db.getHealthSettings()).on) {
            text = S.healthStillOff;
          }
        } catch (_) {}
      }
      if (mounted) _say(text);
    } finally {
      if (mounted) setState(() => _healthBusy = false);
    }
  }

  String _turnOnMessage(HealthReadResult r) {
    switch (r.result) {
      case HealthResult.denied:
        return S.healthDenied(_ios);
      case HealthResult.unavailable:
        return S.healthUnavailable(_ios);
      case HealthResult.busy:
        return S.healthBusy;
      case HealthResult.failed:
      case HealthResult.off:
        return S.healthFailed;
      case HealthResult.done:
      case HealthResult.tooSoon:
      case HealthResult.notAsked:
        break;
    }
    final parts = [S.healthOnDone(r.weightsAdded, r.workoutsAdded)];
    for (final (label, p) in [
      (S.healthReadWeights, r.weights),
      (S.healthReadWorkouts, r.workouts),
    ]) {
      final problem = _problem(label, p.result);
      if (problem != null) parts.add(problem);
    }
    return parts.join(' ');
  }

  String? _problem(String label, HealthResult r) => switch (r) {
    HealthResult.denied => S.healthTypeProblem(label, true, _ios),
    HealthResult.unavailable ||
    HealthResult.failed => S.healthTypeProblem(label, false, _ios),
    _ => null,
  };

  Future<void> _healthType(HealthType type, bool on) async {
    if (_locked || _healthBusy) return;
    final health = AppScope.of(context).health;
    if (health == null) return;
    setState(() => _healthBusy = true);
    final label = type == HealthType.weights
        ? S.healthReadWeights
        : S.healthReadWorkouts;
    try {
      final r = type == HealthType.weights
          ? await health.setReadWeights(on)
          : await health.setReadWorkouts(on);
      if (!mounted) return;
      if (!on) {
        _say(S.healthTypeOff(label));
        return;
      }
      final part = type == HealthType.weights ? r.weights : r.workouts;
      if (part.result == HealthResult.busy) {
        _say(S.healthBusy);
      } else {
        _say(
          _problem(label, part.result) ?? S.healthTypeDone(label, part.added),
        );
      }
    } finally {
      if (mounted) setState(() => _healthBusy = false);
    }
  }

  String _lastRead(HealthSettings s) {
    final a = s.weightsLastReadMs;
    final b = s.workoutsLastReadMs;
    final ms = a == null ? b : (b == null ? a : (a > b ? a : b));
    if (ms == null) return S.healthNotReadYet;
    final now = AppScope.of(context).clock();
    final date = localDateOf(ms, now.offsetMinutes);
    final time = S.timeOfDay(minuteOfDayOf(ms, now.offsetMinutes));
    final today = now.localDate;
    return S.healthLastRead(
      date == today ? time : '${S.dayShort(date, today)}, $time',
    );
  }

  // Layout.

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = notice;
    return PopScope(
      canPop: _working == null,
      child: Scaffold(
        appBar: AppBar(title: const Text(S.settingsTitle)),
        body: SafeArea(
          child: ContentWidth(
            child: Stack(
              children: [
                // Under the cover nothing is reachable by a screen reader.
                ExcludeSemantics(
                  excluding: _working != null,
                  child: Column(
                    children: [
                      if (n != null)
                        ConfirmBar(
                          message: n.message(),
                          onUndo: n.undo == null ? null : undoNotice,
                        ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            _header(S.settingsUnits),
                            _unitsRow(),
                            _header(S.settingsFood),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              minTileHeight: 56,
                              title: const Text(S.settingsMealSlots),
                              subtitle: const Text(S.settingsMealSlotsSub),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: _locked
                                  ? null
                                  : () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const MealSlotsScreen(),
                                      ),
                                    ),
                            ),
                            _header(S.settingsBackup),
                            _action(
                              S.settingsExport,
                              S.settingsExportSub,
                              S.settingsExportButton,
                              _export,
                            ),
                            _action(
                              S.settingsImport,
                              S.settingsImportSub,
                              S.settingsImportButton,
                              _import,
                            ),
                            ..._healthSection(theme),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_working != null) _overlay(_working!),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 4),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );

  Widget _unitsRow() {
    return StreamBuilder<UnitSystem>(
      stream: _units,
      builder: (context, snap) {
        final units = snap.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (units != null)
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<UnitSystem>(
                  showSelectedIcon: true,
                  style: SegmentedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: UnitSystem.imperial,
                      label: Text(S.settingsUnitsImperial),
                    ),
                    ButtonSegment(
                      value: UnitSystem.metric,
                      label: Text(S.settingsUnitsMetric),
                    ),
                  ],
                  selected: {units},
                  onSelectionChanged: _locked
                      ? null
                      : (s) => AppScope.of(context).db.setUnits(s.first),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              S.settingsUnitsNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      },
    );
  }

  Widget _action(
    String title,
    String sub,
    String button,
    Future<void> Function() onTap,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.bodyLarge),
          Text(sub, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _locked ? null : onTap,
            child: Text(button),
          ),
        ],
      ),
    );
  }

  List<Widget> _healthSection(ThemeData theme) {
    if (AppScope.of(context).health == null) return const [];
    final name = S.healthName(_ios);
    return [
      _header(name),
      StreamBuilder<HealthSettings>(
        stream: _health,
        builder: (context, snap) {
          final s = snap.data;
          if (s == null) return const SizedBox.shrink();
          final off = _locked || _healthBusy;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(S.healthTitle(name)),
                subtitle: Text(
                  s.on ? S.healthOnText(name) : S.healthOffText(name),
                ),
                value: s.on,
                onChanged: off ? null : _healthMaster,
              ),
              if (s.on) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(S.healthReadWeights),
                  value: s.weights,
                  onChanged: off
                      ? null
                      : (v) => _healthType(HealthType.weights, v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(S.healthReadWorkouts),
                  value: s.workouts,
                  onChanged: off
                      ? null
                      : (v) => _healthType(HealthType.workouts, v),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(_lastRead(s)),
                ),
                if (_ios)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      S.healthIosManaged,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 56,
                title: const Text(S.healthPrivacyRow),
                trailing: const Icon(Icons.chevron_right),
                onTap: off
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const HealthPrivacyScreen(),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    ];
  }

  /// A cover over the whole screen that shows words and ignores taps.
  Widget _overlay(String words) {
    return Positioned.fill(
      child: Stack(
        children: [
          const ModalBarrier(dismissible: false, color: Colors.black38),
          Center(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(words, textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
