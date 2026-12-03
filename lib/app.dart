// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:flutter/material.dart';

import 'app_info.dart';
import 'app_scope.dart';
import 'clock.dart';
import 'data/database.dart';
import 'data/health_data.dart';
import 'data/off_client.dart';
import 'data/settings_data.dart';
import 'data/weight_data.dart';
import 'platform/backup_files.dart';
import 'platform/barcode.dart';
import 'platform/health_sync.dart';
import 'platform/link_opener.dart';
import 'platform/rest_alert.dart';
import 'platform/weight_widget.dart';
import 'screens/food/food_entry_screen.dart' show FoodEntryScreenState;
import 'screens/home/home_screen.dart';
import 'screens/more/more_screen.dart';
import 'screens/weight/weight_sheet.dart' show weightSheetOpen;
import 'screens/weight/weight_tab.dart';
import 'screens/workouts/rest_timer_bar.dart';
import 'screens/summary/summary_tab.dart';
import 'screens/workouts/workouts_tab.dart';
import 'strings.dart';
import 'util/units.dart';

class DaybookApp extends StatefulWidget {
  const DaybookApp({
    super.key,
    required this.db,
    required this.clock,
    required this.foodsPath,
    this.workerFactory,
    this.camera = const ZxingCamera(),
    this.offClient,
    this.restAlert = const LocalRestAlert(),
    this.healthSync,
    this.backupFiles = const PluginBackupFiles(),
    this.linkOpener = const PluginLinkOpener(),
    this.navigatorObservers = const [],
  });

  final AppDatabase db;
  final Clock clock;
  final Future<String> foodsPath;

  /// Makes the parser worker once the food data is installed. main() passes
  /// [ParseWorker.isolate]; a test passes [ParseWorker.inline] or a function
  /// returning [ParseWorker.inlineWith]. Left out, the app has no parser, which
  /// is fine for a test that never opens the food screen.
  final WorkerFactory? workerFactory;

  /// The barcode camera. A test passes a fake, so no camera is ever opened.
  final BarcodeCamera camera;

  /// The Open Food Facts client. Left out, the app makes the real one; a test
  /// passes one over a mock HTTP client.
  final OffClient? offClient;

  /// The "Rest done" notification. A test passes a fake.
  final RestAlert restAlert;

  /// The phone's health store. Left out, the real one; a test passes a fake.
  /// Nothing calls it while sync is off, which is the default.
  final HealthSync? healthSync;

  /// The save dialog and file picker for Export and Import. A test passes a
  /// fake.
  final BackupFiles backupFiles;

  /// Opens links in the browser and mail app. A test passes a fake.
  final LinkOpener linkOpener;

  /// Observers on the app's navigator. A test passes one to count routes.
  final List<NavigatorObserver> navigatorObservers;

  @override
  State<DaybookApp> createState() => _DaybookAppState();
}

class _DaybookAppState extends State<DaybookApp> {
  late final ParserHost _parser = ParserHost(
    db: widget.db,
    foodsPath: widget.foodsPath,
    factory: widget.workerFactory,
  );

  // The rest timer of the running workout lives here, above every screen.
  late final RestTimer _restTimer = RestTimer(
    widget.clock,
    alert: widget.restAlert,
    db: widget.db,
  );

  late final HealthSyncer _health = HealthSyncer(
    db: widget.db,
    store: widget.healthSync ?? PluginHealthSync(),
    clock: widget.clock,
    inFront: _appInFront,
  );

  // A health read counts only if the app stayed in front for all of it.
  static bool _appInFront() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null ||
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
  }

  late final OffClient _off =
      widget.offClient ??
      OffClient.network(userAgent: offUserAgent(appVersion));

  @override
  void initState() {
    super.initState();
    // The worker starts after the first frame, so it never delays it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _parser.begin();
      // Does nothing at all unless the user turned health sync on.
      unawaited(_health.readIfDue());
      // What an interrupted file pick left behind does not wait for Settings.
      unawaited(widget.backupFiles.tidy().catchError((Object _) {}));
    });
  }

  @override
  void dispose() {
    unawaited(_parser.dispose());
    _restTimer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      db: widget.db,
      clock: widget.clock,
      foodsPath: widget.foodsPath,
      parser: _parser,
      camera: widget.camera,
      off: _off,
      restTimer: _restTimer,
      health: _health,
      backup: widget.backupFiles,
      links: widget.linkOpener,
      child: MaterialApp(
        title: S.title,
        theme: ThemeData(colorSchemeSeed: Colors.teal),
        darkTheme: ThemeData(
          colorSchemeSeed: Colors.teal,
          brightness: Brightness.dark,
        ),
        navigatorObservers: widget.navigatorObservers,
        home: const HomeShell(),
      ),
    );
  }
}

/// Content is one column, at most 600 dp wide, centered when the window is
/// wider. Bars outside it stretch edge to edge.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: child,
      ),
    );
  }
}

/// The five tabs. Tabs whose screens are not built yet are shown but
/// disabled: they are greyed, cannot be selected, and read as disabled to a
/// screen reader.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  static const _today = 0;
  static const _summary = 1;
  static const _workouts = 2;
  static const _weight = 3;

  var _home = GlobalKey<HomeScreenState>();

  // Raised after an import: every tab is built again from the imported data,
  // so nothing it held (a message and its Undo, rows, streams) is left.
  var _generation = 0;
  int _index = _today;

  // The Workouts tab is built the first time it is opened, so the app does not
  // read workouts and the exercise list at start.
  var _workoutsOpened = false;
  // The Summary tab likewise: built when first opened, then kept alive.
  var _summaryOpened = false;

  // The home-screen widget shows the latest weigh-in. Listening to the
  // weights and the units here, and rewriting the widget on every change,
  // means no write path (save, edit, delete, Undo, a units switch, an
  // import) can forget to update it.
  List<WeightEntry>? _rows;
  UnitSystem? _units;
  Clock? _clock;
  StreamSubscription<List<WeightEntry>>? _weightsSub;
  StreamSubscription<UnitSystem>? _unitsSub;
  StreamSubscription<Uri?>? _linksSub;
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Started from the widget: show Today and open the weight sheet.
    readWidgetLaunchLink().then(_onLink);
    // Tapped while the app is already running.
    _linksSub = widgetLinks().listen(_onLink);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_weightsSub != null) return;
    final scope = AppScope.of(context);
    _clock = scope.clock;
    _weightsSub = scope.db.watchWeights().listen((rows) {
      _rows = rows;
      _syncWidget();
    }, onError: (Object _) {});
    _unitsSub = scope.db.watchUnits().listen((units) {
      _units = units;
      _syncWidget();
    }, onError: (Object _) {});
    _scheduleMidnight();
  }

  /// One timer for the next local midnight, by the injected clock, so a phone
  /// left open across midnight moves to the new day.
  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    const day = Duration.millisecondsPerDay;
    final now = _clock!();
    final localMs = now.utcMs + now.offsetMinutes * 60000;
    final wait = day - (localMs % day);
    _midnightTimer = Timer(Duration(milliseconds: wait), () {
      if (!mounted) return;
      setState(() {});
      _syncWidget();
      _scheduleMidnight();
    });
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _weightsSub?.cancel();
    _unitsSub?.cancel();
    _linksSub?.cancel();
    super.dispose();
  }

  void _dataReplaced() {
    if (!mounted) return;
    setState(() {
      _generation++;
      _home = GlobalKey<HomeScreenState>();
    });
  }

  void _syncWidget() {
    final rows = _rows;
    final units = _units;
    if (rows == null || units == null) return;
    writeWeightWidget(rows, units, _clock!().localDate);
  }

  void _onLink(Uri? link) {
    if (!isWeightLink(link) || !mounted) return;
    // A weight sheet is already open: leave it in front, on its own tab.
    if (weightSheetOpen) return;
    // The food screen is open: the sheet opens over it, the typed text stays,
    // and the "Weight saved" bar is shown on that screen, where it can be
    // seen (Home is underneath).
    final food = FoodEntryScreenState.active;
    if (food != null) {
      food.openWeightSheet();
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _index = _today);
    // Home's own method, so its confirmation bar applies here too.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _home.currentState?.openWeightSheet(),
    );
  }

  /// "Today" comes from the clock, so draw the shell and the tabs again when
  /// the app comes back (it may be a new day), and refresh the widget's
  /// "Today" wording.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final scope = AppScope.of(context);
      scope.restTimer?.appResumed();
      // Does nothing at all unless the user turned health sync on.
      unawaited(scope.health?.readIfDue());
      setState(() {});
      _syncWidget();
      _scheduleMidnight();
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = AppScope.of(context).clock().localDate;
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _index,
          children: [
            HomeScreen(
              key: _home,
              today: today,
              onOpenWeightTab: () => setState(() => _index = _weight),
              onOpenSummary: () => setState(() {
                _index = _summary;
                _summaryOpened = true;
              }),
            ),
            _summaryOpened
                ? SummaryTab(
                    key: ValueKey('summary-$_generation'),
                    today: today,
                    selected: _index == _summary,
                  )
                : const SizedBox.shrink(),
            _workoutsOpened
                ? WorkoutsTab(
                    key: ValueKey('workouts-$_generation'),
                    today: today,
                    selected: _index == _workouts,
                  )
                : const SizedBox.shrink(),
            KeyedSubtree(
              key: ValueKey('weight-$_generation'),
              child: WeightTab(today: today),
            ),
            MoreScreen(onImported: _dataReplaced),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          // A tab's message does not follow the user to another tab. All of
          // them: hiding only the current one leaves a queued Undo behind.
          ScaffoldMessenger.of(context).clearSnackBars();
          setState(() {
            _index = i;
            if (i == _workouts) _workoutsOpened = true;
            if (i == _summary) _summaryOpened = true;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: S.tabToday,
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: S.tabSummary,
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center),
            label: S.tabWorkouts,
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_weight_outlined),
            selectedIcon: Icon(Icons.monitor_weight),
            label: S.tabWeight,
          ),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: S.tabMore),
        ],
      ),
    );
  }
}
