// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../app_scope.dart';
import '../../clock.dart';
import '../../data/cardio_data.dart';
import '../../data/database.dart';
import '../../data/met_table.dart';
import '../../data/settings_data.dart';
import '../../math/calorie_budget.dart';
import '../../strings.dart';
import '../../util/dates.dart';
import '../../util/units.dart';
import '../weight/weight_sheet.dart' show OffsetAt, systemOffsetAt;
import 'activity_search.dart';

/// What the screen hands back when it closes after a write: the stored row,
/// read back from the database.
sealed class CardioResult {
  const CardioResult(this.row);

  final CardioSession row;
}

class CardioSaved extends CardioResult {
  const CardioSaved(super.row, {required this.edited});

  /// True for a change to an existing session (no Undo is offered for it).
  final bool edited;
}

class CardioDeleted extends CardioResult {
  const CardioDeleted(super.row);
}

/// Set from the request until the screen closes, so a second tap opens
/// nothing. Each request owns its own token and only the owner clears it, so
/// an old screen cannot clear the flag of a newer one. The screen also
/// releases it when it leaves the tree: when the whole tree is unmounted (a
/// test, an app restart) the push never completes, and without that the
/// screen could never open again in the process.
Object? _openToken;

void _release(Object? token) {
  if (token != null && identical(_openToken, token)) _openToken = null;
}

/// Opens the cardio screen over the tab bar: a new session, or [editing] a
/// logged one. Completes when it closes, with what it wrote or null. A second
/// request while one is open does nothing.
Future<CardioResult?> openCardioScreen(
  BuildContext context, {
  CardioSession? editing,
  OffsetAt offsetAt = systemOffsetAt,
}) async {
  if (_openToken != null) return null;
  final token = _openToken = Object();
  try {
    return await Navigator.of(context, rootNavigator: true).push<CardioResult>(
      MaterialPageRoute(
        // Closes with an X, as the frames show.
        fullscreenDialog: true,
        builder: (_) =>
            CardioScreen(editing: editing, offsetAt: offsetAt, token: token),
      ),
    );
  } finally {
    _release(token);
  }
}

final _decimal = RegExp(r'^(\d+[.,]?\d*|[.,]\d+)$');

double? _parseDecimal(String text) {
  final t = text.trim();
  if (!_decimal.hasMatch(t)) return null;
  final v = double.tryParse(t.replaceAll(',', '.'));
  return v != null && v.isFinite ? v : null;
}

/// A number as typed back into a field: up to two decimals, no trailing zeros.
String _plain(double v) {
  var s = v.toStringAsFixed(2);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s;
}

/// The stored duration as the Duration field shows it: whole minutes, and for
/// a session of under half a minute (an import can have one) a decimal, never
/// "0".
String _minutesText(int seconds) {
  final whole = (seconds / 60).round();
  if (whole > 0) return '$whole';
  final tenths = (seconds / 6).round() / 10;
  return (tenths < 0.1 ? 0.1 : tenths).toStringAsFixed(1);
}

/// What the preview of the entry and the estimate came to, for either a new
/// session or an edit.
class _Shown {
  const _Shown({
    required this.entry,
    required this.group,
    required this.mph,
    required this.fromPace,
    required this.inBand,
    required this.weightKg,
    required this.kcal,
    required this.kept,
  });

  final MetActivity? entry;
  final MetGroup? group;
  final double? mph;
  final bool fromPace;
  final bool inBand;
  final double? weightKg;
  final double? kcal;
  final bool kept;
}

/// The cardio screen (cardio.html frames 1 to 4): one screen to log a session,
/// or to edit one. Nothing is pushed on the way to Save.
class CardioScreen extends StatefulWidget {
  const CardioScreen({
    super.key,
    this.editing,
    this.offsetAt = systemOffsetAt,
    this.token,
  });

  final CardioSession? editing;
  final OffsetAt offsetAt;

  /// The request that opened this screen, released when the screen is
  /// disposed.
  final Object? token;

  @override
  State<CardioScreen> createState() => _CardioScreenState();
}

class _CardioScreenState extends State<CardioScreen>
    with WidgetsBindingObserver {
  late AppDatabase _db;
  late Clock _clock;
  var _started = false;

  MetTable? _table;
  var _loadFailed = false;
  var _previewFailed = false;
  var _units = UnitSystem.imperial;
  List<RecentActivity> _recents = const [];

  /// The activity picked: its code goes in [CardioInput.activityCode].
  MetActivity? _activity;

  /// Editing: true while the activity picked is another than the stored one.
  /// Worked out each time, so picking Walking and then Running again is no
  /// change.
  bool get _activityChanged {
    final row = _row;
    final table = _table;
    final picked = _activity;
    if (row == null || table == null || picked == null) return false;
    final code = row.activityCode;
    return !_same(code == null ? null : table.byCode(code), picked);
  }

  /// The entry the user chose with Change, or null.
  MetActivity? _entryPick;

  final _duration = TextEditingController();
  final _durationFocus = FocusNode();
  final _distance = TextEditingController();
  final _distanceRow = GlobalKey();
  final _durationRow = GlobalKey();
  final _heart = TextEditingController();
  final _kcal = TextEditingController();

  // What an edit was opened with. A field left as it was gives the stored
  // value back, never a number read from the rounded text.
  var _initDuration = '';
  var _initDistance = '';
  var _initKcal = '';

  late Now _opened;
  Now? _at;
  var _futureTime = false;

  _Shown? _shown;
  var _seq = 0;

  /// A new session scrolls the list just far enough to bring Distance into
  /// view while Duration has the cursor. It ends for good when the user
  /// scrolls the list or the cursor leaves Duration (the pick from Other...
  /// starts it again on purpose).
  var _pinDuration = false;

  var _saving = false;
  var _failed = false;
  var _deleteFailed = false;
  var _gone = false;
  String? _problem;
  var _asking = false;

  CardioSession? get _row => widget.editing;
  bool get _editing => _row != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pinDuration = !_editing;
    _durationFocus.addListener(_durationFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final scope = AppScope.of(context);
    _db = scope.db;
    _clock = scope.clock;
    _opened = _clock();
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _release(widget.token);
    _durationFocus.dispose();
    _duration.dispose();
    _distance.dispose();
    _heart.dispose();
    _kcal.dispose();
    super.dispose();
  }

  /// The keyboard came up or went away, or changed its height.
  @override
  void didChangeMetrics() => _keepDistanceInView();

  /// A screen left open while the phone was away would keep the old time.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_editing || _at != null || _saving) return;
    setState(() => _opened = _clock());
    _refresh();
  }

  Future<void> _load() async {
    final MetTable table;
    try {
      table = await MetTable.load();
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
      return;
    }
    var units = UnitSystem.imperial;
    var recents = const <RecentActivity>[];
    try {
      units = await _db.getUnits();
      recents = await _db.recentActivities(table);
    } catch (_) {
      // The screen still opens; saving says if the database is not working.
    }
    if (!mounted) return;
    setState(() {
      _table = table;
      _units = units;
      _recents = recents;
      final row = _row;
      if (row == null) {
        _activity = recents.isEmpty ? null : recents.first.entry;
      } else {
        final code = row.activityCode;
        _activity = code == null ? null : table.byCode(code);
        _initDuration = _minutesText(row.durationSeconds);
        _duration.text = _initDuration;
        final d = row.distanceMeters;
        if (d != null) {
          _initDistance = S.cardioDistanceField(d, units);
          _distance.text = _initDistance;
        }
        final hr = row.avgHeartRate;
        if (hr != null) _heart.text = '$hr';
        final own = row.kcalOverride;
        if (own != null) {
          _initKcal = _plain(own);
          _kcal.text = _initKcal;
        }
      }
    });
    // A new session with an activity picked: Duration is next, so it takes the
    // cursor. With none picked (first use) the cursor stays out of the way, so
    // the keyboard does not cover Other... and the prompt.
    final primary = FocusManager.instance.primaryFocus;
    if (!_editing &&
        _activity != null &&
        (primary == null || primary is FocusScopeNode)) {
      _durationFocus.requestFocus();
    }
    _keepDistanceInView();
    _refresh();
  }

  // What is typed

  int? get _secondsOrNull {
    final t = _duration.text.trim();
    final row = _row;
    if (row != null && t == _initDuration && t.isNotEmpty) {
      return row.durationSeconds > 0 ? row.durationSeconds : null;
    }
    final m = int.tryParse(t);
    return m == null || m <= 0 ? null : m * 60;
  }

  /// The distance in meters: null when empty or not a number. Left as it was
  /// opened, an edit gives back the stored meters.
  double? get _meters {
    final t = _distance.text.trim();
    final row = _row;
    if (row != null && t == _initDistance) return row.distanceMeters;
    final v = _parseDecimal(t);
    if (v == null) return null;
    return _units == UnitSystem.imperial ? milesToMeters(v) : kmToMeters(v);
  }

  double? get _override {
    final t = _kcal.text.trim();
    final row = _row;
    if (row != null && t == _initKcal && t.isNotEmpty) return row.kcalOverride;
    return _parseDecimal(t);
  }

  int? get _heartRate => int.tryParse(_heart.text.trim());

  String? get _durationProblem {
    final t = _duration.text.trim();
    if (t.isEmpty) return null;
    // Left as it was opened, the stored duration is fine, however short.
    final row = _row;
    if (row != null && t == _initDuration && row.durationSeconds > 0) {
      return null;
    }
    final m = int.tryParse(t);
    return m == null || m <= 0 ? S.cardioDurationBad : null;
  }

  String? get _distanceProblem {
    final t = _distance.text.trim();
    return t.isEmpty || _parseDecimal(t) != null ? null : S.cardioDistanceBad;
  }

  String? get _heartProblem {
    final t = _heart.text.trim();
    if (t.isEmpty) return null;
    final v = int.tryParse(t);
    return v == null || v <= 0 ? S.cardioHeartBad : null;
  }

  String? get _kcalProblem {
    final t = _kcal.text.trim();
    return t.isEmpty || _parseDecimal(t) != null ? null : S.cardioKcalBad;
  }

  bool get _canSave =>
      !_saving &&
      !_gone &&
      _table != null &&
      (_editing || _activity != null) &&
      _secondsOrNull != null &&
      _durationProblem == null &&
      _distanceProblem == null &&
      _heartProblem == null &&
      _kcalProblem == null;

  /// The day the session is on: the picked one, else today (new) or the
  /// stored one (edit).
  String get _day => _at?.localDate ?? _row?.localDate ?? _opened.localDate;

  // The input

  CardioInput _input(int seconds) {
    final row = _row;
    if (row == null) {
      return CardioInput(
        activityCode: _activity?.code,
        entryCode: _entryPick?.code,
        durationSeconds: seconds,
        distanceMeters: _meters,
        avgHeartRate: _heartRate,
        kcalOverride: _override,
      );
    }
    final meters = _meters;
    final code = _activityChanged ? _activity?.code : row.activityCode;
    // Keep the stored entry unless the pace or another activity could change
    // it, or the user picked one.
    final paceChanged =
        seconds != row.durationSeconds ||
        (meters == 0 ? null : meters) != row.distanceMeters;
    final entry =
        _entryPick?.code ??
        (_activityChanged || paceChanged ? null : row.activityCode);
    return CardioInput(
      activityCode: code,
      entryCode: entry,
      durationSeconds: seconds,
      distanceMeters: meters,
      avgHeartRate: _heartRate,
      kcalOverride: _override,
    );
  }

  Future<void> _refresh() async {
    final table = _table;
    if (table == null || _gone) return;
    final row = _row;
    if (row == null && _activity == null) {
      if (_shown != null) setState(() => _shown = null);
      return;
    }
    final seq = ++_seq;
    final seconds = _secondsOrNull;
    _Shown? shown;
    try {
      if (row == null) {
        final p = await _db.cardioPreview(
          table,
          activityCode: _activity!.code,
          entryCode: _entryPick?.code,
          durationSeconds: seconds,
          distanceMeters: _meters,
          localDate: _day,
        );
        shown = _Shown(
          entry: p.entry,
          group: p.group,
          mph: p.mph,
          fromPace: p.fromPace,
          inBand: p.inBand,
          weightKg: p.weightKg,
          kcal: p.kcal,
          kept: false,
        );
      } else {
        final p = await _db.editPreview(
          table,
          row.id,
          _input(seconds ?? 0),
          at: _at,
        );
        shown = _Shown(
          entry: p.entry,
          group: p.group,
          mph: p.mph,
          fromPace: p.fromPace,
          inBand: p.inBand,
          weightKg: p.weightKg,
          kcal: p.kcal,
          kept: p.keptStored,
        );
      }
    } catch (e) {
      // A session that is gone can only be an edit's.
      if (e is StateError && row != null) {
        if (mounted && seq == _seq) setState(() => _gone = true);
        return;
      }
      // No preview: the bar says so, and a number typed by the user is used.
      if (mounted && seq == _seq) {
        setState(() {
          _shown = null;
          _previewFailed = true;
        });
      }
      return;
    }
    if (!mounted || seq != _seq) return;
    setState(() {
      _shown = shown;
      _previewFailed = false;
    });
    // The matched line above Duration may have appeared or changed.
    _keepDistanceInView();
  }

  /// A stored duration like "0.4" is replaced whole by what is typed next, as
  /// the field takes digits only and "0.4" plus a 5 would read "045". Done
  /// when the field is tapped and when it gains focus any other way.
  void _selectShortDuration() {
    final t = _duration.text;
    if (t == _initDuration && t.contains('.')) {
      _duration.selection = TextSelection(baseOffset: 0, extentOffset: t.length);
    }
  }

  void _durationFocusChanged() {
    if (!_durationFocus.hasFocus) {
      _pinDuration = false;
      return;
    }
    _selectShortDuration();
    _keepDistanceInView();
  }

  /// On a small phone the rows above Duration are tall and the keyboard takes
  /// the rest, so Distance would sit under the bar. While the keyboard is up
  /// and Duration has the cursor on a new session, and until the user scrolls
  /// or the cursor leaves Duration, the list is scrolled only as far as brings
  /// the Distance row fully into view, and not at all when it is in view
  /// already (no animation, so the list does not ignore a touch). That keeps
  /// the activity chips and Other... in view wherever there is room for them.
  /// Run when the keyboard's height changes and when the list of activities or
  /// the matched line has appeared. With no keyboard the list is left alone,
  /// so the chips and the matched line stay in view. With no activity picked it
  /// is left alone too, so Other... and the prompt stay in view; the pick runs
  /// it again.
  void _keepDistanceInView() {
    if (!_pinDuration || !_durationFocus.hasFocus || _activity == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final field = _durationFocus.context;
      if (!mounted || !_pinDuration || field == null || _activity == null) {
        return;
      }
      if (!_durationFocus.hasFocus) return;
      if (View.of(context).viewInsets.bottom <= 0) return;
      final distance = _distanceRow.currentContext;
      final duration = _durationRow.currentContext;
      if (distance == null || duration == null) return;
      Scrollable.ensureVisible(
        distance,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      // With too little room for both rows (a large text size), the field with
      // the cursor wins.
      Scrollable.ensureVisible(
        duration,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  void _changed() {
    setState(() {
      _failed = false;
      _deleteFailed = false;
      _problem = null;
    });
    _refresh();
  }

  // Choosing

  /// Running, Walking and Bicycling are each one activity, whichever of their
  /// entries is in use; an Other row is its own.
  bool _same(MetActivity? a, MetActivity? b) {
    final t = _table;
    if (a == null || b == null || t == null) return false;
    final ka = t.groupOf(a.code)?.name ?? a.code;
    final kb = t.groupOf(b.code)?.name ?? b.code;
    return ka == kb;
  }

  /// Picks the activity [a] belongs to. With [asEntry] (a Running, Walking or
  /// Cycling row found with Other...) that row is also the entry in use, as if
  /// it had been chosen with Change. A new activity clears the preview, so the
  /// matched line, the Change list and the number never belong to the one
  /// before.
  void _pick(MetActivity a, {bool asEntry = false}) {
    final other = !_same(_activity, a);
    if (!other && !asEntry) return;
    setState(() {
      if (other) {
        _activity = a;
        _entryPick = null;
        _shown = null;
      }
      if (asEntry) _entryPick = a;
    });
    _changed();
  }

  Future<void> _other() async {
    final table = _table;
    if (table == null || _asking) return;
    _asking = true;
    try {
      final a = await showActivitySearch(context, table);
      if (a != null && mounted) {
        _pick(a, asEntry: table.groupOf(a.code) != null);
        // The search took the cursor: on a new session, Duration is next.
        if (!_editing && _duration.text.isEmpty) {
          _pinDuration = true;
          _durationFocus.requestFocus();
        }
      }
    } finally {
      _asking = false;
    }
  }

  Future<void> _changeEntry(MetGroup group, MetActivity? inUse) async {
    if (_asking) return;
    _asking = true;
    try {
      // The general entry is one of Walking's bands: list it once.
      final entries = [
        if (!group.bands.any((b) => b.code == group.general.code)) group.general,
        ...group.bands,
      ];
      final a = await showModalBottomSheet<MetActivity>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 600),
        builder: (_) => _EntryList(
          title: S.cardioEntriesTitle(S.cardioName(group.name)),
          entries: entries,
          inUse: inUse?.code,
        ),
      );
      if (a == null || !mounted) return;
      setState(() => _entryPick = a);
      _changed();
    } finally {
      _asking = false;
    }
  }

  // Date and time

  Now get _current {
    final picked = _at;
    if (picked != null) return picked;
    final row = _row;
    if (row == null) return _opened;
    return Now.fromLocal(
      row.localDate,
      minuteOfDayOf(row.startedAtMs, row.tzOffsetMinutes),
      row.tzOffsetMinutes,
    );
  }

  Future<void> _changeTime() async {
    if (_asking) return;
    _asking = true;
    try {
      setState(() => _futureTime = false);
      final cur = _current;
      final day = parseDate(cur.localDate);
      final today = parseDate(_opened.localDate);
      final first = DateTime(2000);
      var initial = DateTime(day.year, day.month, day.day);
      final last = DateTime(today.year, today.month, today.day);
      if (initial.isBefore(first)) initial = first;
      // A row can be dated after today (after travelling west).
      if (initial.isAfter(last)) initial = last;
      final date = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: last,
      );
      if (date == null || !mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(
          hour: cur.minuteOfDay ~/ 60,
          minute: cur.minuteOfDay % 60,
        ),
      );
      if (time == null || !mounted) return;
      final minute = time.hour * 60 + time.minute;
      final local = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      final picked = Now.fromLocal(
        formatDate(DateTime.utc(date.year, date.month, date.day)),
        minute,
        widget.offsetAt(local),
      );
      if (picked.utcMs > _clock().utcMs) {
        setState(() => _futureTime = true);
        return;
      }
      setState(() => _at = picked);
      _changed();
    } finally {
      _asking = false;
    }
  }

  // Writing

  String _problemText(CardioProblem p) => switch (p) {
    CardioProblem.noActivity => S.cardioNeedActivity,
    CardioProblem.badDuration => S.cardioDurationBad,
    CardioProblem.badDistance => S.cardioDistanceBad,
    CardioProblem.badNumber => S.cardioHeartBad,
  };

  Future<void> _save() async {
    if (!_canSave) return;
    final seconds = _secondsOrNull!;
    final table = _table!;
    setState(() {
      _saving = true;
      _failed = false;
      _deleteFailed = false;
      _problem = null;
    });
    try {
      final row = _row;
      final CardioSession saved;
      if (row == null) {
        saved = await _db.saveCardio(table, _input(seconds), _at ?? _opened);
      } else {
        saved = await _db.editCardio(row.id, table, _input(seconds), at: _at);
      }
      if (!mounted) return;
      Navigator.of(context)
          .pop<CardioResult>(CardioSaved(saved, edited: row != null));
    } on CardioRefused catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = _problemText(e.problem);
      });
    } catch (e) {
      // A full disk, a closed database: stay open, keep what was typed. Only
      // an edit can find its session gone.
      if (!mounted) return;
      final row = _row;
      setState(() {
        _saving = false;
        if (e is StateError && row != null) {
          _gone = true;
        } else {
          _failed = true;
        }
      });
    }
  }

  Future<void> _delete() async {
    final row = _row;
    if (row == null || _saving || _gone) return;
    setState(() {
      _saving = true;
      _failed = false;
      _deleteFailed = false;
    });
    try {
      final deleted = await _db.deleteCardio(row.id, _clock());
      if (!mounted) return;
      Navigator.of(context).pop<CardioResult>(CardioDeleted(deleted));
    } on StateError {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _gone = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _deleteFailed = true;
      });
    }
  }

  // Words

  String _kcalText(double v) => S.count(roundForDisplay(v));

  String _activityName() {
    final a = _activity;
    final t = _table;
    if (a == null || t == null) {
      final row = _row;
      return row == null ? '' : S.cardioName(row.activityName);
    }
    return S.cardioName(t.groupOf(a.code)?.name ?? a.description);
  }

  /// The lines under the chips: which Compendium entry is in use and why.
  List<String> _matchedLines() {
    final shown = _shown;
    if (shown == null) return const [];
    final entry = shown.entry;
    if (entry == null) {
      final met = _row?.met;
      return [
        met == null ? S.cardioNoEntry : S.cardioKeptMet(met.toStringAsFixed(1)),
      ];
    }
    final lines = [
      S.cardioMatched(entry.description, entry.code, entry.metText),
    ];
    final group = shown.group;
    if (group == null) return lines;
    final mph = shown.mph;
    if (_entryPick != null) {
      lines.add(S.cardioChosenEntry);
    } else if (shown.fromPace && mph != null) {
      final pace = S.cardioPace(mph, _units);
      lines.add(
        shown.inBand ? S.cardioPaceIn(pace) : S.cardioPaceNearest(pace),
      );
    } else {
      lines.add(
        entry.code == group.general.code
            ? S.cardioGeneralEntry
            : S.cardioUsedLastTime,
      );
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final table = _table;
    final shown = _shown;
    final row = _row;
    final seconds = _secondsOrNull;
    final own = _override;
    final yours = own != null && _kcalProblem == null;
    final estimate = seconds == null ? null : shown?.kcal;
    final matched = _matchedLines();
    final at = _current;
    final source = row == null ? null : S.cardioSourceMark(row.source);

    // The calorie bar: always says which number will be used.
    String headline;
    String? sub;
    if (yours) {
      headline = S.cardioBarYours(_kcalText(own));
      if (estimate != null) sub = S.cardioEstimateWas(_kcalText(estimate));
    } else if (!_editing && _activity == null) {
      headline = S.cardioNeedActivity;
    } else if (seconds == null) {
      headline = S.cardioBarNeedsDuration;
    } else if (estimate != null) {
      headline = S.cardioBarEstimate(_kcalText(estimate));
      final met = shown?.entry?.metText ?? row?.met?.toStringAsFixed(1);
      final w = shown?.weightKg;
      if (!shown!.kept && met != null && w != null) {
        sub = S.cardioEstimateFrom(
          met,
          formatWeight(w, _units),
          S.unitWord(_units),
          (seconds / 60).round(),
        );
      }
    } else if (shown != null && shown.entry == null && row?.met == null) {
      headline = S.cardioNoEstimate;
    } else if (shown != null && shown.weightKg == null && !shown.kept) {
      // Said only when the preview really found no weigh-in.
      headline = S.cardioNeedsWeighIn;
    } else {
      // The preview is on its way: nothing new is said.
      headline = _previewFailed ? S.cardioPreviewFailed : '';
    }
    // The bar never scrolls, so it always names the picked activity: with the
    // keyboard up the list above may have it out of view.
    final barName = !_editing && _activity == null ? '' : _activityName();
    final spoken = yours
        ? S.cardioBarSpoken(_kcalText(own), true)
        : estimate == null
        ? headline
        : S.cardioBarSpoken(_kcalText(estimate), false);
    final barLabel = barName.isEmpty
        ? spoken
        : spoken.isEmpty
        ? barName
        : '$barName, $spoken';
    final chips = <Widget>[];
    if (table != null) {
      final listed = [for (final r in _recents) r.entry];
      final picked = _activity;
      if (picked != null && !listed.any((a) => _same(a, picked))) {
        listed.add(picked);
      }
      for (final a in listed) {
        final name = S.cardioName(table.groupOf(a.code)?.name ?? a.description);
        final on = _same(a, _activity);
        chips.add(
          Semantics(
            container: true,
            button: true,
            selected: on,
            label: S.cardioChipSpoken(name, on),
            excludeSemantics: true,
            onTap: _saving ? null : () => _pick(a),
            child: ChoiceChip(
              label: Text(name),
              selected: on,
              onSelected: _saving ? null : (_) => _pick(a),
            ),
          ),
        );
      }
      chips.add(
        Semantics(
          container: true,
          button: true,
          label: S.cardioOtherSpoken,
          excludeSemantics: true,
          onTap: _saving ? null : _other,
          child: ActionChip(
            label: const Text(S.cardioOther),
            onPressed: _saving ? null : _other,
          ),
        ),
      );
    }

    final VoidCallback? changeEntry = table == null || shown?.group == null || _saving
        ? null
        : () => _changeEntry(shown!.group!, shown.entry);
    final change = table == null || shown?.group == null
        ? null
        : TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: changeEntry,
            child: Semantics(
              label: S.cardioChangeEntrySpoken,
              excludeSemantics: true,
              child: const Text(S.change),
            ),
          );

    Widget field(
      TextEditingController c,
      String label,
      String unit, {
      String? error,
      String? hint,
      bool decimal = false,
      int maxLength = 6,
      bool last = false,
    }) {
      final input = TextField(
          controller: c,
          focusNode: c == _duration ? _durationFocus : null,
          enabled: !_saving,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              decimal ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]'),
            ),
            LengthLimitingTextInputFormatter(maxLength),
          ],
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            errorText: error,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => _changed(),
          onTap: c == _duration ? _selectShortDuration : null,
          onSubmitted: last ? (_) => _save() : null,
        );
      // The unit is a Text beside the field, as in the weight sheet, so it
      // shows on an empty field too (a suffix hides until the field has focus).
      // Keyed, so the field (and its focus) survives the rows above it
      // appearing when the table has loaded.
      return Padding(
        key: ValueKey('field-$label'),
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          key: c == _distance
              ? _distanceRow
              : c == _duration
              ? _durationRow
              : null,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: input),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(unit, style: theme.textTheme.titleMedium),
            ),
          ],
        ),
      );
    }

    // A long cache extent keeps every row built, so the Distance row can be
    // found for the pin wherever the list is scrolled.
    final list = ListView(
      scrollCacheExtent: const ScrollCacheExtent.pixels(2000),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        if (source != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(source, style: theme.textTheme.bodySmall),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                S.whenAsLabel(at.localDate, at.minuteOfDay, _opened.localDate),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _saving ? null : _changeTime,
              child: Semantics(
                label: S.cardioChangeTimeSpoken,
                excludeSemantics: true,
                child: const Text(S.change),
              ),
            ),
          ],
        ),
        if (_futureTime)
          Semantics(liveRegion: true, child: const Text(S.timeInFuture)),
        if (_loadFailed)
          Semantics(liveRegion: true, child: const Text(S.cardioLoadFailed)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: chips),
        const SizedBox(height: 8),
        if (_activity == null && !_editing && table != null)
          const Text(S.cardioPickPrompt)
        else if (table != null || _editing) ...[
          Text(
            _activityName(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          // Change goes under the text, so a long line is never squeezed.
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(matched.join(' ')),
          ),
          if (change != null) Align(alignment: Alignment.centerLeft, child: change),
        ],
        field(
          _duration,
          S.cardioDuration,
          S.cardioMinUnit,
          error: _durationProblem,
          maxLength: 5,
        ),
        field(
          _distance,
          S.cardioDistance,
          S.distanceUnit(_units),
          error: _distanceProblem,
          decimal: true,
        ),
        field(
          _heart,
          S.cardioHeartRate,
          S.cardioBpm,
          error: _heartProblem,
          maxLength: 3,
        ),
        field(
          _kcal,
          S.cardioCalories,
          S.cardioKcalUnit,
          error: _kcalProblem,
          hint: estimate == null ? null : _kcalText(estimate),
          decimal: true,
          last: true,
        ),
        if (_problem != null) _message(_problem!, theme),
        if (_failed) _message(S.cardioFailed, theme),
        if (_deleteFailed) _message(S.cardioDeleteFailed, theme),
        if (_gone) _message(S.cardioGone, theme),
      ],
    );
    // A drag of the list by the user is theirs: the list is left where it is.
    final body = NotificationListener<ScrollStartNotification>(
      onNotification: (n) {
        if (n.dragDetails != null) _pinDuration = false;
        return false;
      },
      child: list,
    );

    final keyboardUp = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bar = Material(
      color: theme.colorScheme.surfaceContainer,
      child: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      container: true,
                      liveRegion: true,
                      label: barLabel,
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (barName.isNotEmpty)
                            Text(
                              barName,
                              key: const ValueKey('cardio-bar-name'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          Text(
                            headline,
                            // With the keyboard up the bar stays short at a
                            // large text size; the spoken label is whole.
                            maxLines: keyboardUp ? 2 : null,
                            overflow: keyboardUp ? TextOverflow.ellipsis : null,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    // Dropped while the keyboard is up: the bar is then short
                    // enough to leave the fields room.
                    if (sub != null && !keyboardUp) Text(sub),
                    if (yours && estimate != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: _saving
                            ? null
                            : () {
                                _kcal.clear();
                                _changed();
                              },
                        child: const Text(S.cardioUseEstimate),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(72, 56)),
                onPressed: _canSave ? _save : null,
                child: const Text(S.save),
              ),
            ],
          ),
        ),
      ),
    );

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(S.cardioTitle),
          actions: [
            if (_editing)
              PopupMenuButton<void>(
                tooltip: S.cardioMenu,
                enabled: !_saving && !_gone,
                itemBuilder: (_) => [
                  PopupMenuItem<void>(
                    onTap: _delete,
                    child: const Text(S.delete),
                  ),
                ],
              ),
          ],
        ),
        body: Column(
          children: [
            Expanded(child: ContentWidth(child: body)),
            bar,
          ],
        ),
      ),
    );
  }

  Widget _message(String text, ThemeData theme) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: TextStyle(
          color: theme.colorScheme.error,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );
}

/// The group's entries, each with its MET, for Change (cardio.html frame 2).
class _EntryList extends StatelessWidget {
  const _EntryList({
    required this.title,
    required this.entries,
    required this.inUse,
  });

  final String title;
  final List<MetActivity> entries;
  final String? inUse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleLarge),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(S.cancel),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final e in entries)
                Semantics(
                  container: true,
                  button: true,
                  label:
                      '${S.cardioEntryRow(e.description, e.metText)}'
                      '${e.code == inUse ? ', ${S.cardioInUse}' : ''}',
                  excludeSemantics: true,
                  onTap: () => Navigator.of(context).pop(e),
                  child: InkWell(
                    key: ValueKey('entry-${e.code}'),
                    onTap: () => Navigator.of(context).pop(e),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                e.description,
                                style: e.code == inUse
                                    ? const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('MET ${e.metText}'),
                                if (e.code == inUse) const Text(S.cardioInUse),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
