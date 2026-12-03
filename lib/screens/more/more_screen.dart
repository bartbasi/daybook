// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../../app_scope.dart';
import '../../data/food_library_data.dart';
import '../../strings.dart';
import '../goals/goals_screen.dart';
import '../my_foods/my_foods_screen.dart';
import '../saved_meals/saved_meals_screen.dart';
import '../workouts/exercise_picker.dart' show openExerciseList;
import 'about_screen.dart';
import 'settings_screen.dart';

/// Things set up once and changed rarely: the saved meals, the foods and
/// recipes you made.
class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key, this.onBeforeImport});

  /// Passed to Settings: called just before an import writes.
  final VoidCallback? onBeforeImport;

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  Stream<List<SavedMealDetail>>? _saved;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _saved ??= AppScope.of(context).db.watchSavedMeals();
  }

  /// "Usual breakfast and 1 more" (settings frame 1).
  static String _summary(List<SavedMealDetail> meals) => meals.isEmpty
      ? S.moreSavedMealsNone
      : S.moreSavedMealsSummary(meals.first.meal.name, meals.length - 1);

  @override
  Widget build(BuildContext context) {
    return ContentWidth(
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Semantics(
              header: true,
              child: Text(
                S.moreTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
          ListTile(
            minTileHeight: 56,
            title: const Text(S.moreGoals),
            subtitle: const Text(S.moreGoalsSub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GoalsScreen()),
            ),
          ),
          StreamBuilder<List<SavedMealDetail>>(
            stream: _saved,
            builder: (context, snap) => ListTile(
              minTileHeight: 56,
              title: const Text(S.moreSavedMeals),
              subtitle: snap.hasData ? Text(_summary(snap.data!)) : null,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SavedMealsScreen(),
                ),
              ),
            ),
          ),
          ListTile(
            minTileHeight: 56,
            title: const Text(S.moreMyFoods),
            subtitle: const Text(S.moreMyFoodsSub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MyFoodsScreen()),
            ),
          ),
          ListTile(
            minTileHeight: 56,
            title: const Text(S.moreExercises),
            subtitle: const Text(S.moreExercisesSub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openExerciseList(context),
          ),
          ListTile(
            minTileHeight: 56,
            title: const Text(S.moreSettings),
            subtitle: Text(
              S.moreSettingsSub(
                S.healthName(defaultTargetPlatform == TargetPlatform.iOS),
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    SettingsScreen(onBeforeImport: widget.onBeforeImport),
              ),
            ),
          ),
          ListTile(
            minTileHeight: 56,
            title: const Text(S.moreAbout),
            subtitle: const Text(S.moreAboutSub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
