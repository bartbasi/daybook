// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../data/food_data.dart';
import '../../data/nutrients.dart';
import '../../strings.dart';
import 'food_entry_screen.dart';

/// The message above the action bar. [message] is read each time the bar is
/// drawn. A null [undo] means no Undo button. [failed] replaces the message,
/// with no Undo, when the Undo did not work.
class Notice {
  const Notice(this.message, {this.undo, this.failed = ''});

  final String Function() message;
  final Future<void> Function()? undo;
  final String failed;
}

/// The one message with its Undo, and what to say about the result of the food
/// screen, for each screen that opens meals (Home and the nutrient detail).
/// The Undo of a deleted meal holds that meal's rows in memory; they are
/// dropped when the message goes (one Undo, ten seconds, or another message).
mixin NoticeState<T extends StatefulWidget> on State<T> {
  static const bannerTime = Duration(seconds: 10);

  Notice? notice;
  Timer? _bannerTimer;

  @override
  void dispose() {
    _bannerTimer?.cancel();
    super.dispose();
  }

  void showNotice(Notice n) {
    _bannerTimer?.cancel();
    _bannerTimer = Timer(bannerTime, _hideBanner);
    setState(() => notice = n);
  }

  void _hideBanner() {
    if (mounted) setState(() => notice = null);
  }

  /// Drops the message and its Undo now, with the rows the Undo holds. Import
  /// calls this before it writes.
  void clearNotice() {
    _bannerTimer?.cancel();
    if (mounted) setState(() => notice = null);
  }

  Future<void> undoNotice() async {
    final n = notice;
    if (n == null || n.undo == null) return;
    // Single flight: the message is taken and cleared before anything is
    // awaited, so a second tap finds nothing to undo.
    _bannerTimer?.cancel();
    setState(() => notice = null);
    try {
      await n.undo!();
    } catch (_) {
      // Includes a missing row. The row stays as it was, and the bar says so.
      if (mounted) showNotice(Notice(() => n.failed));
    }
  }

  /// The day a meal was logged for, or null when it is today.
  String? dayNamed(String localDate) {
    final today = AppScope.of(context).clock().localDate;
    return localDate == today ? null : S.dayWord(localDate, today);
  }

  /// Shows what happened in the food screen. [reopen] opens the screen again
  /// from a draft (the Undo of "not saved").
  void showFoodResult(
    FoodEntryResult result,
    void Function(FoodDraft draft) reopen,
  ) {
    final db = AppScope.of(context).db;
    switch (result) {
      case FoodSaved(:final meal, :final edited):
        // Built from the stored meal that was read back, not from the text.
        // An edit has no Undo: the previous version is not kept.
        showNotice(
          Notice(
            () => S.mealSaved(
              meal.slotName,
              meal.totals[Nutrients.energy],
              dayNamed(meal.meal.localDate),
            ),
            // Undo of a save deletes the meal. The rows it returns for a later
            // Undo are not kept: a save's Undo is offered once.
            undo: edited ? null : () => db.deleteMeal(meal.meal.id),
            failed: S.undoMealFailed,
          ),
        );
      case FoodLogged(:final meal, :final what):
        // A whole-meal chip wrote this meal (food-entry frame 12). Undo
        // deletes it, once, like Undo of a save.
        showNotice(
          Notice(
            () => S.mealLogged(
              meal.slotName,
              what,
              meal.totals[Nutrients.energy],
              dayNamed(meal.meal.localDate),
            ),
            undo: () => db.deleteMeal(meal.meal.id),
            failed: S.undoMealFailed,
          ),
        );
      case FoodDeleted(:final deleted):
        final m = deleted.meal;
        showNotice(
          Notice(
            () => S.mealDeleted(
              m.slotName,
              m.totals[Nutrients.energy],
              dayNamed(m.meal.localDate),
            ),
            undo: () => db.undoDeleteMeal(deleted),
            failed: S.undoDeleteMealFailed,
          ),
        );
      case FoodAbandoned(:final draft):
        showNotice(
          Notice(
            () => draft.editingMealId != null
                ? S.mealChangesNotSaved(draft.slotName)
                : S.mealNotSaved(draft.slotName),
            undo: () async {
              // Undo opens the screen again with the text and the picks. It
              // does not wait for the screen: that screen's own result shows
              // its own message when it closes.
              reopen(draft);
            },
            failed: S.undoMealFailed,
          ),
        );
    }
  }
}
