# Phase 4 summary

Phase 4, the build, is finished apart from what is listed under "Not finished" and the checks that need your phones. The plan is in [phase-4-plan.md](phase-4-plan.md). Phase 5 is your own use of the app, and no agent work is done in it until you hand over the friction log.

On 2026-12-04, with the finished build on the Z Fold 5, you answered "works great, continue". That is recorded as the Android half of the gate, and as leave to finish what is left of Phase 4 without you. It is not read as an answer to the decisions below, and the iPhone half of the gate is still open. Phase 5's fixes wait for your notes in [friction-log.md](friction-log.md).

On 2026-12-05 you answered the eight decisions that were listed here:

- The steps permission for health sync (decision 129): keep it.
- The source rule for one Android library under GPL version 2 (decision 150): a written offer from Play, Inc., good for three years, on the License page and in the repo (see below).
- The model rule in CLAUDE.md (its own section below): the session that leads may run on Fable. CLAUDE.md now says so.
- The wger paragraph in NOTICE (decision 77): confirmed as written.
- The 128 exercise descriptions under CC BY-SA 3.0 (decision 79): accepted for the iPhone build.
- The disk space call inside the iPhone app (see "Known gaps"): try the first upload as it is. Only if Apple refuses it does Daybook carry its own copy of device_info_plus (BSD 3-Clause) with those two lines removed, recorded in docs/dependencies.md. Declaring a reason that is not true is not an option.
- Barcode lookups on the App Store privacy label: "Data not collected". A scan sends the barcode number, and with it the phone's network address, straight to Open Food Facts; Play, Inc. receives nothing and no Open Food Facts code is in the app. Apple's wording counts data sent to you or to partners whose code is in your app. The manifest already says the same, and the scan screen tells the user the number is looked up on Open Food Facts.
- The Apple Developer account steps in docs/ios-testflight.md: later. You use the Android build for the Phase 5 weeks first. Until then the iPhone cannot be installed on (see "Not finished") and the iPhone half of the gate stays open.

Later on 2026-12-05 you approved Phase 4 and said the iPhone is paused for now: the Android version is to be finished first. So the approval stands with the iPhone half of the gate put off, not met. You also approved the written offer for decision 150 as drafted, with its three year promise and bartbasi@gmail.com (the Feedback address in NOTICE) as the address to write to. It is on the License page under desugar_jdk_libs and in docs/dependencies.md, and a test keeps the two word for word the same. And you said Phase 5 has started: you are using the Android build and keeping the friction log.

On 2026-12-06 you confirmed the reading: the Android release comes first. That changes Phase 6, which had both stores going live close together, and PHASES.md now carries a dated line saying so. Nothing in the app is changed in Phase 5 until you hand over the friction log.

The iPhone part is paused by your word: the Apple account steps, the first TestFlight upload, and the iPhone checks under "To check on your phones". Still open on the Android side are the Z Fold 5 checks in that same list and the "Known gaps to decide later", which can be looked at during the Phase 5 weeks.

Worth knowing, further down: an import can bring back health records you deleted after the backup was made (decision 134); on a small phone a different cardio activity costs a scroll, and first use is 5 taps (decisions 137 and 138); at 320 by 568 with the largest text the 1-tap routine start needs a scroll (Known gaps); the file picker writes file names to Android's system log when something fails (Known gaps).

## Status

| Step | State |
|---|---|
| 0 Changes to Phase 2 work | Done. Reviewed, pushed, CI green on main at the time |
| 1 Weight entry and widget | Done. Reviewed and pushed. Widgets and timings still need your phones |
| 2 Food parser and meal entry | Done. Parser, food data layer, live re-parsing, the food entry screen, the correction sheet, the chips row, saved meals, barcode scanning, the food and recipe editors and the food speed tests are done, reviewed and pushed, and the temporary Data check screen is removed. Step 2 is complete |
| 3 Goals and daily budget | Done. Reviewed and pushed: the budget math, the Goals screen, Other nutrients, Home's budget card and meters, "left today" on the food screen, and the budget scenario tests |
| 4 Resistance training | Done. The exercise library and the workout data layer are done, reviewed and pushed. The workout screens (the tab, the running workout, the set sheet, the rest timer in the app, the finish summary, and the way back from Home) are done, reviewed and pushed. The routine editor, the exercise picker, your own exercises, exercise detail and the weekly volume screen are done, reviewed and pushed. The alert when a rest ends, the workout speed tests and the workout device flow are done and reviewed. Step 4 is complete apart from the checks on your phone |
| 5 Cardio | Done and reviewed. The MET table, the estimate, the cardio screen, Home's Exercise rows, the speed test and the device flow |
| 6 Summaries | Done and reviewed. The data, the day view, top foods, the week, and the sample day test: the brief's breakfast and run give 1,266 eaten of 2,521 and 1,255 left on Home and on the Summary alike |
| 7 Health sync | Done and reviewed. Reading weigh-ins and workouts, off by default, and its Settings section. Built on CI for Android and the iPhone simulator. Never run against a real health store: that needs your phones |
| 8 About, settings, units | Done and reviewed. Settings (units, meal slots, export, import, health), About, the License page, and one test file that proves all six speed targets under flutter test (see "Not finished" for the device tests) |

## On your phone now

A release build of the work so far was installed on the Z Fold 5 on 2026-11-13, at your request, straight from this machine. No earlier Daybook build was on the phone, so nothing had to be uninstalled. It was replaced the same day with a build of commit b4775a4, installed over the first one, so anything you had logged is still there. It has weight entry, the Weight tab, the weight widget, and food entry: type a meal, tap a line to fix the food or the amount, save, edit or delete a logged meal from Home. There are no chips, saved meals list, barcode scanning or food editor in that build. The app started cleanly with no errors in its own log.

It was replaced again that evening with a build of commit 88fa76c, installed over the last one, so what you logged is still there. This one has the chips, saved meals, barcode scanning, the food and recipe editors and "My foods and recipes". It asks for the camera only when you first open the scan screen. It started cleanly with no errors in its own log. Goals and the calorie budget are not in it yet.

On 2026-12-04 it was replaced with a build of commit a93a9f0, the finished Phase 4 work, installed over the last one, so what you logged is still there. It was built on this computer for 64-bit ARM (40.9 MB as installed from here). It started cleanly: the process stayed up and its log showed no errors from Daybook, only the phone's usual graphics messages. Everything under "To check on your phones" for the Z Fold 5 can be checked on this build.

## Before you install the Phase 4 build

Uninstall the Phase 2 test build from your phone first, or clear its data. The database layout changed before any release (see the first decision below), and the old build's database is not migrated. This matters only on a phone that still has the Phase 2 build. The Z Fold 5 does not: the layout has not changed since the build that is on it, and a new build installs over that one.

## Decisions made during the build

Each is the recommended option from the plan's open questions, or a small call made when a review found a problem. Say if you want any changed.

1. **Schema version 1 was amended, with no version 2.** Nothing has been released, and a version 2 would have needed code to read version 1 backups that nobody has. `goals.fixed_calories` became `calories`, and `meals.saved_meal_id` was added so saved meal chips can be ordered by use.
2. **The metric weight range is 22.7 to 453.6 kg**, not the 23 to 450 kg in the wireframe note. That is exactly 50 to 1,000 lb. With the rounder numbers, a weight entered at the pound limit could not be edited after switching to kilograms.
3. **Weigh-ins are listed by their saved day first**, then by time. After travel across time zones, sorting by clock time alone could show an earlier day's weigh-in as the latest.
4. **The "Weight saved" message on Home is a bar above the buttons, with Undo for 10 seconds.** The usual pop-up message at the bottom of the screen would have covered the + Food, Weight and Cardio buttons.
5. **A weigh-in cannot be given a time in the future.** The date picker already stopped at today; a time later today is refused too.
6. **Four Android permissions that the widget library brings in are removed.** The home-screen widget package links Android's WorkManager, which adds wake lock, network state, run at boot and foreground service permissions. Daybook uses none of those features, so the app's manifest removes them. At step 1 the app declared only internet access (for barcode lookups) and one standard AndroidX permission. The full list as built is under "Test and CI results".
7. **The widget shows the date of the last weigh-in, not "Today".** For example "Thu, Nov 12, 7:02 am". The widget is only redrawn when the app runs, so "Today" would still be showing the next morning.
8. **The widget's bottom line is always "Tap to log".** The wireframe had "Logged today. Tap to log again" after a weigh-in, which has the same stale-text problem.
9. **The time shown on the weight sheet is the time saved.** That is the moment the sheet opened, or the moment the app last came back to the front with the sheet open, not the moment Save was tapped. A sheet opened at 11:59 pm and saved at 12:01 am stores the weigh-in at 11:59 pm on the day it showed. A sheet left open overnight and saved in the morning stores the morning.
10. **Thirty-eight places where the parser grammar was silent or contradicted itself were settled while building it.** None changes a worked example. They are written into parser-grammar.md, and section 14.3 there lists the ones you would notice, each of which you can overrule. The main ones: a period after a word that only looks like a unit ends the sentence ("I ate a candy bar. Coffee."); a product called "Coca-Cola 330ml" does not stop "330ml milk" meaning 330 ml of milk; your own names of two or more words are kept whole, so a saved "Big Mac" is not read as a large "mac"; "coffee with no sugar" gives one line, not a second "not found" one; "cookie" and "cookies" find the same food; "pb&j" and "pb and j" are the same alias.
11. **Deleting a meal is a real delete, and Undo works while the app stays open.** Weigh-ins are only marked deleted, because a health sync could otherwise bring them back; meals are never synced. Marking meals instead would mean every total in the app has to remember to skip them, and one miss would silently count a deleted meal.
12. **Four synonyms were added to the parser's list:** "skim milk" and "nonfat milk" mean fat free milk, "bbq" means barbecue, and "cereal" alone means ready-to-eat cereal (it had been matching hot cooked cereal with no Guess marker).
13. **Backspacing does not lose a correction.** As first specified, changing "2 slices toast" to "3 slices toast" by backspacing the 2 dropped the bread you had picked, because for one keystroke the item read as a different food. A picked food is now held while you keep editing that same item and comes back when its words match again. It is dropped once you move on to another item, or if you delete the item.
14. **The unit picker in the correction sheet offers only what can be typed.** Changing an amount there rewrites the text, and some portion names cannot be typed back ("drink (12 fl oz)"). The picker lists grams, ounces and the portions that read back as the same thing, and every rewrite is checked before it is applied.
15. **Aliases are stored as you typed them.** They are compared on the fly, so a later change to the comparison rules cannot make saved aliases stop working. A test also pins the keys the app stores for learned corrections: after release, changing one means migrating stored data.
16. **The speed tests run in their own CI step.** Run beside the rest of the suite they failed once from machine load alone. The budgets are unchanged.
17. **Editing a logged meal has no Undo.** Saving an edit replaces the meal's lines, and the earlier version is not kept. Deleting a whole meal, and saving a new one, both offer Undo. Say if you want Undo after an edit too; it needs a little more in the data layer.
18. **Undo of a saved meal keeps what the app learned from it.** If you corrected "toast" to a bread, saved, then tapped Undo, the meal is removed but the correction is still remembered.
19. **Home lists each meal's foods by the first word of their names** ("Egg, Bread, Butter, Coffee, Cream"). The wireframe showed the words as typed; a stored line keeps the food's name, not the typed words.
20. **A count with no unit is shown as "2, 100 g".** Some wireframe frames showed "2 egg, 100 g"; the grammar gives a count no unit word.
21. **On the food screen the text box is always at the top, under the meal chips.** Lines that were not typed (a logged meal being edited, and later scans and chips) are listed under it, before the typed lines. Two wireframe frames drew them above the box; keeping the box fixed is what stops it scrolling out of view while you type.
22. **Changing one item of a typed saved meal turns it into its items for that meal.** If you type "usual breakfast" and then change or remove one of its items, the saved meal's name is replaced by its items as ordinary lines, and the change applies to that line. The saved meal itself is not altered and nothing is learned from it.
23. **No dotted underline in the text box under a picked item's words.** The wireframe drew one. Styling part of a live text field risks the keyboard's own composing and selection, so the line under the box carries the "Your pick" marker instead.
24. **At double text size on the cover screen, with the keyboard up and an item not found, there is no room for the lines.** The top row, the text box and the "Fix 1 item" button stay on screen, and the lines come back when the keyboard goes down. Text is never shrunk to make room.
25. **A food you pick for a line that was not typed (a logged meal being edited, a scan, a chip) is not marked "Your pick" and is not learned.** Learning is tied to the words you typed, and such a line has none.
26. **When nothing matches in the correction sheet's search, the sentence saying so sits under the search box.** The wireframe had it above; at large text it pushed the box out of view.
27. **The chips are two rows, not one.** The food entry wireframe draws whole meals ("Same as yesterday" and saved meals) in one row and recent and frequent foods in a second, each with its own label and each scrolling sideways. docs/design/speed-targets.md says "one row". The wireframe was followed. A row with nothing to show is left out.
28. **"Same as yesterday" does not count as a use of a saved meal.** It copies yesterday's entries as a new meal and stores no saved meal with it, even when yesterday's meal came from one. So the order of the saved meal chips reflects only the times you logged a saved meal by its chip or its name. Say if a copy should count too.
29. **The recent and frequent foods are from the 30 days up to today**, also when you are filling in an older day.
30. **Closing the saved meal editor with unsaved changes drops them, with no question and no Undo.** The wireframes say nothing here, and the plan allows a confirmation only for Import. The food entry screen offers Undo for typed text; the editor does not. Say if it should.
31. **A saved meal cannot be saved with no items.** The editor says "Add at least one item." To get rid of one, use Delete in its menu, which has Undo.
32. **The saved meal editor has its own copy of the typing code from the food entry screen** (about 250 lines) so that the reviewed food screen did not have to be taken apart. The reviewer checked the copy against the same rules. Sharing the code is a clean-up for later, not a behavior change.
33. **A barcode already on your phone is used without asking Open Food Facts.** If the barcode belongs to a food you made, or to a product you scanned before, the scan uses that food and sends nothing. Any other barcode sends exactly one request. This works with no connection and sends less, but a product scanned before is not refreshed if Open Food Facts later corrects it. The plan said "exactly one request per scan"; this makes it "at most one". Say if a scan should always ask.
34. **"Add it as your own food" after a barcode is not found comes with the food editor** (task 2.12, decision 51).
35. **The scan screen has "Type the number instead"**, as the wireframe draws it, built as a number field with Look up and a way back to the camera. A typed number must be 8, 12, 13 or 14 digits and its last digit must check out, so a typo cannot pull up a different product.
36. **Barcodes are kept in one form.** A US 12 digit barcode is stored with a leading 0 (its 13 digit form), and the short barcode on small US packages is expanded to its full form, so a scanned and a typed number are the same product.
37. **Impossible values from Open Food Facts are dropped.** A negative value, more than 100 g of a nutrient in 100 g of food, or more than 900 kcal in 100 g is treated as not listed. A product with no usable calorie value counts as not found.
38. **A product with no serving size on Open Food Facts is added as 100 g and marked Assumed.** One with a serving size is added as 1 serving, as the wireframe shows.
39. **The sheet opened from the saved meal editor has no "Scan its barcode".** Scanning is on the food entry screen only.
40. **The app grew by about 8 MB with the barcode scanner** (36.0 MB for the build on your phone, from 27.9 MB). The plan set 15 MB of growth as the point to stop and ask you. The scanner reads barcodes on the phone with no Google services; that code is the size.
41. **The food editor asks for an amount, a unit (serving, grams or milliliters) and, for a serving, an optional weight.** The wireframe drew "1 [piece] = [ ] g" with a unit you name yourself. The stored food has one built-in serving, so a named unit such as "slice" is added under Portions with its weight. Numbers typed for any amount are stored per serving or per 100: 90 kcal per 50 g is kept as 180 per 100 g, and reads that way when the food is opened again.
42. **The barcode field in the food editor is typed, not scanned.** The wireframe draws a Scan button there. The scan screen as built looks the number up on Open Food Facts, which is not wanted when you are entering your own food. The number is checked the same way as on the scan screen.
43. **Scanned products are listed under "My foods and recipes"**, as the wireframe says, marked as scanned. They cannot be edited. Deleting one (with Undo) is the way to fix a wrong product: the next scan of that barcode asks Open Food Facts again.
44. **Opening a recipe works its numbers out again from its ingredients as they are now.** If an ingredient food was edited since, the recipe shows the new totals and saving stores them. Until you open and save the recipe, typing its name in a meal uses the totals from the last save. Meals already logged never change.
45. **A recipe cannot contain itself**, directly or through another recipe. Its totals would grow on every save.
46. **"Create a food" and "Scan its barcode" are offered only from the food entry screen**, not from the sheet inside the recipe editor or the saved meal editor. To use a new food in a recipe, make the food first.
47. **Deleting a food frees its barcode.** Undo puts it back unless another food took that barcode in between, and says so if it did.
48. **A number typed like "1,000" is refused in the food editor**, with a request to type it without the comma, because it could mean one thousand or one. "1,5" and "0,125" are read as decimals.
49. **Saved meals keep their own copy of each item's numbers.** Editing or deleting a food does not change a saved meal that contains it.
50. **While the keyboard is up, a message on the food entry screen takes the place of the totals line.** On the cover screen at double text size there are 500 dp above the keyboard: the top row, the text box, the totals and Save already fill them, so a message had nowhere to go without cutting something off. The Save button stays, and the totals come back when the message goes or the keyboard goes down. With the keyboard down both show, and every message shows in full. With the keyboard up a message takes at most two fifths of the height above the keyboard; a longer one scrolls, with a scrollbar that is always shown, and never shows less than two full lines. In the tests' wide font the longest message scrolls at double text size; on a phone it should fit in full, which is on the checklist below.
51. **The offer after a barcode is not found reads "No product found for (number). Add it as your own food?" with a button that says "Add it".** The wireframe has the question in the message. The short button always fits without shrinking its text; a screen reader says "Add it as your own food". The message goes after 10 seconds like any other, except when a screen reader is on, when it stays until used.
52. **The weekly rates in metric are 0.1, 0.25, 0.5, 0.75 and 1 kg, at 7,700 kcal per kg**, beside 0.25, 0.5, 1, 1.5 and 2 lb at 3,500 kcal per lb, as the Goals wireframe lists them. 7,700 is the usual round figure; the exact conversion of 3,500 per lb is 7,716, a difference of about 2 kcal a day at 1 kg a week.
53. **Exercise calories count cardio and resistance workouts**, as the brief says. For each session the number you typed wins over the estimate. A deleted cardio session is left out.
54. **The calorie goal is stored as a whole number, and the numbers on Home always add up.** The goal, the exercise added back and the food are each rounded for display, and the "left" figure is worked out from those three rounded numbers, so the line under the big number is always a true sum.
55. **The low intake notice with no sex on file uses the lower line, 1,200.** This can only happen when you type your own calorie number without filling in the profile. The wireframes did not cover it. With a profile it is under 1,500 for men and under 1,200 for women; a goal exactly on the line gets no notice.
56. **The Daily Values were checked against the regulation text** (21 CFR 101.9(c)(8)(iv) and (c)(9), as current on 2026-11-12), all 22 values and their units. Total sugars and trans fat have no Daily Value and so no default goal.
57. **The Goals screen stays open after Save and says what was saved**: "Saved. Your goal is N kcal a day, from today." The wireframes do not say whether it closes. Leaving the screen without Save drops every change with no question, as the saved meal editor does.
58. **Goals for other nutrients are saved together with the rest of Goals.** Changing one under "Other nutrients" is kept on the screen, marked as not saved yet, and written when you tap Save on Goals. They belong to the same record as the calorie goal, which is saved as a whole.
59. **If you switch between lb and kg after saving a weekly rate, the saved rate is shown as it was saved** ("0.5 lb a week") with none of the choices selected, until you pick one. Moving you to the nearest choice in the new unit would change your calorie goal without your asking.
60. **The working on the Goals screen shows each number, not an equation.** Each line is rounded on its own, so 1,736 times 1.375 can show as 2,388 while the rounded numbers multiply to 2,387. If the weight or profile behind a saved goal has changed since, the screen shows the saved goal, the working from today's numbers, and one sentence saying they differ and that Recalculate updates it.
61. **With no weigh-in yet, the Goals screen says so in a sentence** and points to Today for logging one, or to using your own number. The wireframes show no weigh-in button on Goals.
62. **Home's budget card says "kcal left" or "kcal over" in words**, with no minus sign, and each macro meter carries its numbers in words ("86 of 150 g"), so nothing depends on color.
63. **The "left today" line on the food entry screen hides in one tight case**: text larger than 1.3 times normal, the keyboard up, and at least one item still to fix. On the cover screen there is no room for it then. It comes back when the keyboard goes down or the item is fixed. The rule goes by text size, not by measured room, so it also hides on the unfolded screen in that state, where it would have fitted.
64. **Leaving the macro fields empty means no macro goals.** If you clear them, or switch between grams and percent and leave the new fields empty, saving removes the macro goals you had. The screen says so before you save: "Saving with these empty removes your macro goals."
65. **In percent mode Save waits until the percents add to 100**, as the wireframe says. The line "Adds to 95%. 5% left." says why.
66. **A workout's time and calories run from its start to its last logged set**, not to the moment Finish is tapped. A workout left open overnight would otherwise add thousands of calories to the day's budget (3.5 MET for 15 hours is about 4,400 kcal). A workout with no logged set has no calorie estimate. You can always type your own number.
67. **A planned set you did not log stays stored with the finished workout, unmarked, and is never shown or counted.** The wireframe says such sets are "removed" at Finish and that Resume brings them back; keeping the rows is what lets Resume do that with nothing extra to go wrong. They appear in an export as sets with no completion time.
68. **An exercise can be in a workout or routine only once.** The wireframes neither show nor forbid a repeat. Say if you want the same lift twice in one session.
69. **"Start again" copies the exercises and the number of sets from that workout, with weights and reps from the last time each exercise was done**, which can be a later workout. This is what Phase 3 decided. With two workouts on one day, the later one stands for that day.
70. **A record needs an earlier workout to beat.** The first time you do an exercise nothing is marked "New record", a tie is not a record, and sets with no weight (body weight) are not counted for records. Sets of 13 or more reps can be the heaviest but give no estimated one-rep max.
71. **The estimated one-rep max of a single rep is the weight itself.** The Epley formula as written gives 207 lb for 200 lb done once, which reads wrong beside "Heaviest 200 lb x 1". For 2 to 12 reps it is Epley: 180 lb for 8 gives 228 lb. It is shown as whole lb, or kg to one decimal.
72. **A workout belongs to the day it started**, also when it runs past midnight. A workout finished with nothing logged is kept (so Resume can undo an accidental Finish) but is not offered under "Start again".
73. **"Replace exercise" works only before any of its sets are logged.** After that, add the new exercise instead, so logged work is never replaced.
74. **The exercise list is 925 exercises from wger.de, with no images.** 967 had English text; 42 are left out: 38 template copies named "(Custom)", an importer leftover, a routine listed as an exercise, and two with Spanish names. The tool that builds the list names each rule, and assets/exercises/README.txt lists them.
75. **Nine exercise descriptions are left out because wger's own record says the text came from a commercial site or magazine** (MuscleWiki, ExRx, bodybuilding.com, Real Simple, carinatum.com, Men's Fitness). CLAUDE.md says nothing is copied from commercial apps, and a wger user cannot license someone else's text. The exercises stay in the list with their names and muscles. Say if you would rather drop only the MuscleWiki one, which is the only one that names an app.
76. **Credits follow wger's record.** 862 entries name an author as wger gives it (a name, a username, sometimes "wger.de"). 20 had an email address as author and say "wger.de contributor", as you decided. 43 have no author recorded anywhere and also say "wger.de contributor". The exercise screen shows the "Text by" line only where there is a description to credit.
77. **NOTICE now lists the wger data under "Third-party data"**, beside USDA and Open Food Facts: "Exercise data from the wger project (https://wger.de), by wger.de contributors, under the Creative Commons license set for each exercise (CC BY-SA 4.0, CC BY-SA 3.0 or CC0 1.0). It is in assets/exercises/, and the README.txt there lists the changes made." Without it, NOTICE's additional terms could be read as applying to that data, which the Creative Commons licenses do not allow. This is a change to NOTICE that you did not ask for: please confirm or reword it. Confirmed as written on 2026-12-05.
78. **The About text for wger gains two things over what you approved**: "and CC0" in the license list, since 20 entries are CC0, and the sentence "Descriptions were changed from HTML to plain text.", because CC BY-SA asks us to say when we changed the material. docs/data-sources.md marks both for you.
79. **128 exercises are under CC BY-SA 3.0, whose wording on "technological measures" sits badly with App Store copy protection.** Version 4.0 (777 entries) softens this. It is a known grey area that many apps on the App Store live with, wger's own among them. The choice is to accept it or to leave those 128 descriptions out of the iPhone build. Recommended: accept. This is not legal advice. Accepted on 2026-12-05.
80. **Weekly volume counts sets in ten muscle groups**: chest, shoulders, triceps, back, biceps, quads, hamstrings, glutes, calves and abs. The wireframe shows eight; glutes and abs are added so those sets are counted. The grouping is Daybook's own: lats and trapezius count as back, brachialis as biceps, soleus as calves, the obliques as abs, serratus anterior as chest. An exercise with no muscles on record uses its wger category when that names one group; 94 exercises have neither (their category is Legs, Arms or Cardio) and their sets count toward no group.
81. **A workout still running adds nothing to the day's budget**, also when you have typed your own calorie number on it. It counts once it is finished.
82. **Starting a workout while one from an earlier day is still running finishes the old one first.** Its time still ends at its last logged set, so a forgotten Finish costs nothing. Without this, Thursday's sets would be logged into Monday's workout and Monday would get days of calories. A workout from earlier today still blocks a new start; "Return to workout" continues it. One edge: someone training across midnight who taps Start by mistake finds the earlier workout finished. Its logged sets are kept, but its planned sets that were not logged are dropped, and there is no way to continue it. An earlier version of this note said Resume brings it back; the reviewer showed that is wrong. Say if you would rather be asked first, or want a way to take the start back.
83. **Removing a set or an exercise from a running workout offers Undo.** The frames show no Undo there, but the plan's rule is that every delete offers one, and a single stray tap could wipe logged sets. Undo puts the same sets back in their old place. It is refused in plain words if the workout was finished in between or the same exercise was added again.
84. **"Empty workout" was hidden until the exercise picker existed**, because until then it would have started a workout nothing could be added to. It is shown now.
85. **On the finish screen, Change then Save without typing keeps the estimate.** Before a review fix it stored the estimate as "your number", which then stayed frozen if you resumed and logged more.
86. **A workout left running from an earlier day shows "Started Mon 5:00 pm"** on its screen, with no running minute count.
87. **Leaving the routine editor with unsaved changes takes two Backs.** The first Back keeps the editor open and says "Your changes are not saved. Tap Save, or go back again to leave without them." The second leaves. There is no popup. If you change something more after the warning, the next Back warns again. The saved meal and food editors do not guard Back at all today; say if they should follow this.
88. **Each wger credit shows two addresses as plain text: the license and the exercise's page on wger.de.** Your 2026-11-08 decision asked for a link. Until step 8 the addresses could only be selected and copied. Since step 8 both are links that open the browser, with the address still shown. The reviewer read both Creative Commons licenses as accepting a written address.
89. **An exercise of your own cannot have the same name as one already in the list.** Case, accents and extra spaces are ignored, so "bénch  press" is refused beside "Bench Press". Your own exercises cannot be edited or deleted yet; no frame shows that.
90. **"Create as your own exercise" appears only once something is typed in the picker**, as the frame shows. Tapping a row in the picker opens the exercise's detail; Add is its own button.
91. **The new exercise form lists muscles by wger's names**, and a few are Latin ("Obliquus externus abdominis", "Serratus anterior"). Say if you want plain names there.
92. **The weekly volume screen leaves out the frame's last line** ("This week so far: Pull A (Mon), Legs (Wed), Push A (Thu)."). It needs a new read of the week's workouts. Say if you want it.
93. **A routine can be saved with no exercises.** The tab then says it has none.
94. **A rest of 0 in a routine reads "3 sets, no rest".** Sets go from 1 to 30 and rest from none to 10:00, in steps of 15 seconds.
95. **"Alert me when rest ends" shows until the alert works on this phone.** The design says "shown once", and that can be read two ways. Built: the row shows on every rest until you tap it and allow notifications; then it is gone. If you refuse, the row stays and can be tapped again. It also comes back if this phone stops allowing Daybook's notifications (you turn them off in the phone's settings, or the data came from a backup of another phone), because otherwise nothing in the app could ask again. So there is no in-app off switch, and someone who never wants the alert sees the row on every rest. The other reading: the row shows on the very first rest only, whatever you do, which would leave no way to turn the alert on later. The first version built was a permanent on and off switch, from a note of mine that contradicted the design; it was changed after review. Say which you want: this, a plain on and off switch, or a row with a "No thanks" that hides it for good.
96. **The alert uses Android's inexact timing that still works when the phone is idle.** It needs no extra permission. See the note under open question 6 below about how late it may be.
97. **While Daybook is open, the end of a rest is the buzz in the app, not a notification.** On Android a notification that already arrived is removed at that moment; on iPhone it is not shown at all while the app is open. A notification that arrives late or is still waiting is removed when you come back to the app.
98. **The notification says "Rest done" and nothing else.** No exercise, weight or reps. It does not come back after the phone restarts.
99. **The notification's small icon is the app icon for now.** Android may draw it as a plain white shape in the status bar until there is a one-colour icon.
100. **One Android build library has a license that is not a permissive one.** The notification plugin needs "core library desugaring", which adds Google's desugar_jdk_libs to the app. Its license is GPL version 2 with the Classpath Exception, read from the library's own published file. It may be combined with GPL version 3 code, and the License page shows its notice. Decision 150 adds the source rule. The other libraries the plugin adds are Apache-2.0, BSD and MIT, all recorded in docs/dependencies.md.
101. **The Compendium table has 1,111 activities, not 1,114.** The plan took 1,114 from the Compendium's own figure. The PDF we build from and the website's 22 heading pages both list the same 1,111 codes. The reviewer checked every row of our file against the PDF by two independent readings and found no mismatch. As far as the reviewer could read the journal article, two of the three missing are Sports activities that neither the PDF nor the website lists, and the third looks like a counting slip in the article. Nothing was guessed or added. Your email to the Compendium team could ask which two Sports activities are meant.
102. **Running, Walking and Bicycling pick a speed band only from the plain, level rows.** Running has 18, Walking 8 (level, firm surface) and Bicycling 6. Rows for uphill, downhill, treadmill, backpack, stroller, backward and Nordic walking keep their place in the "Other..." search but are never picked by pace. Two leisure cycling rows are left out because they sit inside the "under 10 mph" row: 5.5 mph (3.5 MET) and 9.4 mph (5.8 MET). So a 9.4 mph ride is estimated at 4.0 MET, not 5.8. Say if you want those two rows used when the pace matches them exactly.
103. **A row that says "less than 10 mph" does not include 10.** A ride at exactly 10.0 mph uses the "10 to 11.9 mph" row (6.8 MET), not the "under 10" row (4.0). The same holds for walking at exactly 2.0 mph. This is how the Compendium's own rows meet.
104. **The Workouts tab goes back to the top** when a workout's screen closes back to it and when you open the tab from another tab. Before this it kept its place, so after starting a routine from lower down, "Start again" was out of view the next time and the one tap target took a swipe. A side effect: if you scroll down, open a workout and back out, you lose your place in the list.
105. **Editing a cardio session keeps its estimate unless you change the duration, the distance, the entry or the day.** Changing only your own calorie number, the heart rate or the time of day leaves the estimate as it was, even if a weigh-in was added or corrected since. One exception: a session saved with no estimate (no weigh-in yet) gets one the next time it is edited and saved. The screen shows exactly the number that will be stored.
106. **When your pace falls between two speed bands, the nearest band is used and the screen says so**: "Nearest to your pace, 6.5 mph." instead of "Your pace is in this band." The wording is mine.
107. **A hand-picked entry is kept on edit.** If you choose an entry with Change, a later edit of only the heart rate or calories keeps it. It is picked again by pace only when you change the duration or distance.
108. **"Used last time" means the most recent session of that activity by start time**, sessions read from Health Connect or Apple Health included.
109. **Cardio has no upper limits.** Duration and distance must be above 0 and a heart rate, when given, above 0. A typo of 300 minutes for 30 is accepted. Say if you want limits or a "that looks long" line.
110. **A new cardio session's time is when you open the screen.** The frames show "Today, 12:00 pm" for a 30 minute run logged at 12:31, which could also be read as "now minus the duration". Change sets another day or time. Say if you want the start worked out from the duration.
111. **Home's Exercise section lists the day's cardio sessions and finished workouts.** A cardio row opens its session to edit. A finished workout's row cannot be tapped yet, because there is no screen for a finished workout.
112. **The matched line uses the Compendium's own words**, for example "Running, 6-6.3 mph (10 min/mile)", not the frame's "6 to 6.3 mph", so nothing is reworded.
113. **Picking a running, walking or cycling row from the "Other..." search** picks that activity and keeps that row as your chosen entry, as if you had picked it with Change.
114. **Editing a cardio session shows a message with no Undo.** Deleting one has Undo, and so does saving a new one.
115. **"Log cardio" on the Workouts tab** sits under the routines, beside New routine and Empty workout, and stays there while a workout is running. (Replaced by decision 139.)
116. **On the Summary, a nutrient is "Over" only when the percent shown is above 100.** So a row never says "100%" and "Over" together. Home's meters decide from the grams shown ("70 of 70 g" is not over). The two screens can differ when a total is within one unit of its goal; each row agrees with itself.
117. **Calories are not a row in the Summary's nutrient list.** They are in the card above it, which uses the same numbers as Home.
118. **The week's "eaten of budget" sentence counts only days that have both food and a budget**, so it always adds up. The headline average is over every day with food. In a first week where goals start on Tuesday, Monday's food is in the average but not in the sentence.
119. **A day counts as "with food" if anything was logged**, so a coffee-only day is in the averages.
120. **Days before your first saved goals have no nutrient goals at all**, not even the Daily Values. Say if the Daily Values should apply from the start.
121. **In the week's top foods, a food you renamed during the week shows its latest name.**
122. **The frame's iron "42% of 18" is a slip.** The sample day's iron is 7.4676 mg, which is 41%. The reviewer worked out every other number on that frame from the bundled food data and they are right.
123. **Settings that describe this phone are never taken from a backup, and an import keeps this phone's own values for them.** They are the rest alert and the health sync switches (decision 134). A backup made on a phone that allows notifications must not turn the alert on for a phone that never did.
124. **A backup is refused, and nothing is changed, when it holds values the app could not use**: a calorie goal that is not above zero, negative macros, a weigh-in outside the allowed range, negative calories or durations, ids that would stop later saves, no usable meal slot, or more than one workout still running.
125. **Before the "Replace all data?" question, the backup is test-imported into a throwaway copy**, so a file that passes the check will import.
126. **When you archive the meal slot that is the default from midnight, the next rule's slot takes over from midnight.**
127. **A renamed meal slot shows its new name on past days too.** Archiving a slot hides it from the pickers and keeps its past meals.
128. **The import confirmation counts strength workouts and cardio sessions separately.** The frame says only "workouts".
129. **Health sync asks Health Connect for a fifth kind of data, steps, which the plan did not list.** The health package reads step records with every workout, and without that permission Android workouts come back empty with no error. Daybook never stores or shows steps, and the privacy text says so. Each kind is now read on its own, so unticking Steps on Health Connect's screen only stops workouts, not weigh-ins. Your choice: keep it; or drop it, and Android then reads weigh-ins only (it is one line). A reviewer also noted that Google Play asks for a reason for each health data type an app requests. Kept, by your answer of 2026-12-05.
130. **A health read counts only if Daybook stayed open in front for all of it**, and every read looks back 7 days. On Android the health package reports a failed background read as "nothing new", so without this days could be skipped silently.
131. **Calories and distances from the health store that cannot be right are ignored.** Above 25 MET for your weight (or 40 kcal a minute with no weigh-in) the number is dropped and the session gets Daybook's own estimate or none. A pace above 12 mph for a walk, 40 for a run or 80 for a ride drops the distance. This does not catch the common case where two apps' records are added together for one ordinary workout; that still comes through doubled.
132. **Sessions read from the health store get an estimate only for running, walking and cycling.** The plan's answer said "where the type maps to a Compendium row". Other kinds get the health store's own calories or none.
133. **The privacy text that Health Connect links to is a small plain screen of its own**, so tapping that link does not start a second copy of Daybook against the same database. The same words are in Settings. On iPhone the text says Apple Health and does not mention steps.
134. **An import keeps this phone's health switches and clears when it last read**, so the next read goes back 30 days. A side effect: health records from the last 30 days that you deleted in Daybook after the backup was made come back.
135. **iPhone asks to read six kinds of health data** (workouts, three distances, active energy, weight). The Health app decides which are shown. A refusal cannot be detected on iPhone; Apple does not tell apps.
136. **The cardio screen's bar by Save names the picked activity**, which the frame does not show. On a small phone with the number pad up there is not room for the activity's name, the matched line and two fields at once, and the 3-tap target needs Duration and Distance in view, so the list scrolls just enough to show Distance and the name can go out of view. The bar never scrolls. With the keyboard up the bar also drops its detail line.
137. **On a small phone with the keyboard up, choosing a different activity takes a scroll and a tap**, where the design says one tap. The chips are above the fields and do not fit. On a larger phone they stay in view.
138. **On first use the cardio screen opens with no cursor and no keyboard**, so "Other..." is in view. The cursor goes to Duration once an activity is picked. First use is 5 taps.
139. **"Log cardio" is in the top row of the Workouts tab**, beside the title, so it is always in view. "Exercises" moved to the bottom of that tab's list and is also under More. This replaces decision 115.
140. **A cardio preview that cannot be read says "Could not work out the estimate."** Save stays usable.
141. **On the Summary, macro goals read as on Home (whole grams)**, a week's average goal reads like an amount, and only a goal typed on Other nutrients keeps its decimals (two at most).
142. **A meal opened from a nutrient's top foods gets the same messages as on Home**, and if you go back while "Lunch deleted, Undo" is showing, the message follows you to the Summary tab.
143. **A day with no food shows the calories card and "Nothing logged on this day."**, not a list of "not listed" rows.
144. **Nutrient amounts: grams are whole; milligrams and micrograms show one decimal below 10.** There was no rule before.
145. **Removing a meal slot offers Undo.** The plan says deletes offer Undo, and adding the name back would make a new slot.
146. **After an import every tab is rebuilt from scratch**, so an Undo left over from before the import cannot act on the imported data.
147. **Import refuses a file over 256 MB.** A heavy three-year diary is about 63 MB unzipped. Checking and importing that took about 13 seconds each on this computer, in the background with words on screen.
148. **About opens links by trying and handling a refusal**, so the app did not need the manifest entries the plan listed, and gained no permission.
149. **The License page is one scrolling page**: NOTICE, the GPL v3 text, every package's license, then the libraries built into the Android app. The frame showed two rows opening sub pages.
150. **One library needed your decision before any release: desugar_jdk_libs, GPL version 2 with the Classpath Exception.** It may be linked into Daybook, but GPL version 2 says shipped object code must come with its source or a written offer of it. The options are a written offer on the License page and in the repo, or attaching that library's source archive to each GitHub release. The License page shows its copyright notices and where its source is. This extends decision 100. It is not legal advice. On 2026-12-05 you chose the written offer and approved its wording; it is on the License page and in docs/dependencies.md.
151. **With the keyboard up, the cardio bar hides its detail line**, so "MET 9.3, 181.8 lb, 30 min" and "Estimate was 383." are not shown until the keyboard goes. "Use estimate" stays. Without this the bar pushed the fields off a small screen at the largest text size.
152. **The sample day test types a lunch of its own.** The brief gives the breakfast and the run but no lunch, and the frames show Lunch at 776 kcal. The test types "chicken 200g, rice 1 cup, 2% milk, apple", which the real food data makes 776 kcal with the frame's protein and carbs. With it, every number on Home and on the Summary matches the frames, except iron (decision 122).
153. **Export builds the backup in the background**, as import already did. On a heavy three-year diary the screen used to freeze for about 10 seconds; the longest pause is now under a tenth of a second on this computer. The file is the same, byte for byte.
154. **A health read caught around an import throws away what it read**, so nothing from before the import is written into the imported data, and the import never waits for the health store.
155. **Daybook depends directly on the Android half of the file picker**, pinned to the version the file picker already used. It is the only way to reach the call that clears the record of a pick that was interrupted. The two must be updated together.
156. **Daybook needs Android 8.0 or later** (minSdk 26), because the health package requires it. The plan had allowed for this.
157. **The iPhone privacy manifests declare only what is true.** The app and the widget each say no tracking and no data collected, and name UserDefaults. The disk space call inside a library is not declared, because none of Apple's allowed reasons fits it (see "Known gaps" and the decisions at the top).
158. **The privacy manifest lines were put into the Xcode project by hand**, eight lines, where the widget target itself was added by a script on a Mac runner. CI's iOS build proves both files end up inside the built app. docs/ios-widget.md says how to put them back if the target is ever made again.
159. **The device test writes its earlier days into the database before the app starts**, through the app's own data layer, and removes them at the end even when a flow fails. Nothing in the app was changed for it. It runs only on CI's emulator and simulator.
160. **No device test is ever run against your phone**, because Flutter's device test commands uninstall the app when they finish. The phone parser benchmark from the plan is dropped for that reason.

## Open questions from the plan: answered

Bart approved the recommended option for each on 2026-11-13 ("your recommendations are approved"). They are in phase-4-plan.md section 9:

- **iPhone for the gate (2):** signing and TestFlight setup move to the end of Phase 4. You do the Apple Developer account steps by hand. This was left to the very end and is not proven: see "Not finished".
- **Compendium permission (3):** cardio is built with the 2024 values now, and the reply (or your decision to go ahead without one) is a condition of release in Phase 6. The email is still yours to send.
- **Cardio with no distance typed (4):** the Compendium's general entry for the activity (Running 12145, Walking 17190, Bicycling 01014).
- **Imported workouts (5):** every session from Health Connect or Apple Health is imported; a strength session logged in both places counts twice until one is deleted.
- **Rest alert on Android (6):** no extra permission; the alert may be a few seconds late. **This may need a second look.** The reviewer of the alert points out that Android allows an alert of this kind to arrive late by up to three quarters of the wait, so a 90 second rest could alert up to about 67 seconds late. That is from Android's rules and has not been measured. The phone list below has a timed check. If it is that late, the other option (asking for the exact alarm permission, a second prompt on a system settings page) comes back to you with the numbers.
- **Exercise images (7):** none shipped, and the "Some illustrations by Everkinetic" sentence is dropped from About.
- **Items missing from the brief (8):** only a one-line "Daybook collects no data" statement in About is added. First-run setup, hiding the weight on the widget, a weight typo check and calorie quick-add wait for the Phase 5 friction log.

## Phone backups and the "data stays on the device" promise: answered

Android backs up every app's data to the user's own Google account unless the app opts out, and an iPhone does the same to iCloud. Daybook does not opt out, so with phone backup turned on, Daybook's database is in that backup. Nothing goes to Play, Inc. or anyone else either way.

Bart approved the recommended option on 2026-11-13: phone backups keep working, and About and the privacy policy say so plainly: "Daybook sends nothing to us or anyone else. If your phone's own backup is on, it includes Daybook's data like any other app." Someone who replaces a phone keeps their history without having to export first. About carries this wording.

## The model rule in CLAUDE.md

CLAUDE.md says agents use Sonnet 5.5 or Opus 5.5 only, never Fable. In this phase every implementation agent ran on Sonnet 5.5 or Opus 5.5 and every reviewer on Opus 5.5. The session that coordinates them, makes the rulings recorded above, writes this summary and makes the commits has been running on Fable 5.2, and the commits carry that name in their co-author line. That goes against the rule as written. You were asked to either add a line to CLAUDE.md allowing the coordinating session to run on Fable, or switch the session's model. On 2026-11-13 you said to continue and that the recommendations were approved, without naming this point, so the work has continued the same way and CLAUDE.md is unchanged. If you want the rule to match what is happening, add that line to CLAUDE.md yourself, or switch the model.

On 2026-12-05 you chose to allow it. CLAUDE.md now has one more line under "Models": the lead/architect session, which coordinates the agents, may run on Fable, the agents it starts stay on Sonnet 5.5 or Opus 5.5, and reviewers stay on Opus 5.5.

## Review findings worth knowing

- **Weight edit after a unit switch (fixed before release).** Editing only the time of a weigh-in after switching between pounds and kilograms rewrote the stored weight from the rounded number on screen. 50.6 lb could come back as 50.7 lb. An edit now keeps the stored weight unless the number was changed.
- **Two midnight bugs found by the independent test pass (fixed).** With the app left open across midnight, Home kept showing yesterday as today and a new weigh-in was not called "today". And a weigh-in typed before midnight but saved after it was stored under the next day although the sheet showed the earlier time.
- **A keyboard height below zero broke four sheets in test builds (fixed).** On an iPhone the keyboard's height can be reported a hair below zero for a frame while it slides away. The weight sheet, the set sheet, the workout calorie sheet and the food correction sheet used it as padding, which is an error in a test build: the sheet and then the whole screen turned into an error box. In a release build nothing would have been seen, by the reviewer's reading. This was the real cause of the iOS simulator test that failed now and then on "Weight saved"; the lead first put that down to test timing and was wrong. The height is now never taken as less than zero.
- **The workout device flow failed on the emulator the first time it ran (fixed, test only).** With the real keyboard up, the routine editor scrolls the name field back into view, and a tap during that short scroll is ignored. The flow now taps only when the target can be hit. A person is not affected. While fixing it the reviewer found the Workouts tab kept its scroll position, which was a real problem (decision 104).

## First guesses that are plainly wrong

A reviewer tried about 190 everyday foods through the parser. Most were right. These come back wrong, all marked Guess, so one correction fixes each for good. In Phase 3 you chose to accept poor single-word defaults and look again after using the app (grammar open question 7). This is the list to look at then.

| Typed | First guess |
|---|---|
| tofu | Tofu yogurt |
| spaghetti | Spaghetti sauce |
| granola | Cookie, granola |
| chocolate | Chocolate milk |
| peas | Blackeyed peas |
| salad | Cabbage salad |
| caesar salad | Caesar dressing |
| egg roll | Egg bread roll |
| pop tart | Freezer pop |
| curry | Beef curry |
| oreos | A McFlurry with Oreo cookies |
| sparkling water | A branded mineral water |
| walnuts | Walnut oil |
| pizza | Pizza rolls |
| tea | Ginger tea |
| cream | Ice cream |

Parser speed on the development machine, against the budgets (a phone will be slower; the phone benchmark was not written, see "Not finished"):

| What | Budget | Measured |
|---|---|---|
| Typing the example meal, per keystroke, through the background worker | 8 ms at the 95th percentile | about 2 ms |
| Typing misspelled words, per keystroke | 8 ms at the 95th percentile | about 3.8 ms; worst single keystrokes 8 to 10 ms |
| A 10-item meal of foods not seen before | 25 ms | about 10 ms |
| Building the food index at start | 1,500 ms | about 350 ms |

More behaviors to know about:
- "coffee, black" reads "black" as a second food and guesses black beans. "black coffee" is fine.
- "kiwis" and other plurals of words ending in "i" ("zucchinis", "martinis") are not reduced to the singular, because of an exception meant for words like "basis". They still find the food through typo correction, as a guess.
- Amounts a reviewer found odd while testing the correction sheet: "2 strips bacon" does not read "strips" as a unit, so the amount is assumed (16 g); "half an avocado" comes to 15 g; "1 glass orange juice" is assumed at 248 g; and for cheddar, a typed "1 slice" means a 9 g cracker-size slice.
- A word that is spelled right but is not in the USDA data can be "corrected" into another food as a guess: "skyr" becomes a Skor toffee bar.

## Known gaps to decide later
- **A changed amount is written with a singular unit.** Changing "2 slices sourdough toast" to 3 in the correction sheet gives "3 slice sourdough toast". It reads back as the right food and amount; only the wording is off. The fix belongs in the parser's rewrite (write the unit's own plural when the amount is not 1).
- **Changing the food on a counted line keeps the count, not the weight.** "4 eggs" changed to oatmeal gives 4 cups of oatmeal, not the eggs' 200 g. The amount as written is tried first and the weight second. Say if you would rather the weight came first for plain counts.

- **Text typed in the food box is lost if Android kills the app in the background** (for example after switching to another app for a while). The text is kept through folding, rotation and a failed save, and closing the screen offers Undo, but it is not written to disk until Save. Saving a draft when the app is paused would cover it.

- **A phone that reports no camera at all shows an empty camera area on the scan screen**, with no words. The scanner library says nothing in that case. "Type the number instead" and the X still work.
- **License notices for the code built into the Android and iPhone apps** are listed by hand in lib/screens/more/native_licenses.dart and must be checked by hand when a library is updated. docs/dependencies.md carries the sources.
- **The saved meal editor does not scroll the line you are typing into view**, as the food entry screen does. With many items and the keyboard up you may have to scroll by hand.
- **Chips look the same for the moment a save is running.** They do nothing then, and the screen closes right after, so no word or shape was added.

- **With a screen reader on, the "Add it" message stays until it is used**, and while the keyboard is up it keeps the totals line hidden. Closing the keyboard brings the totals back. A "Not now" button on that message would be the fix if this turns out to bother anyone.


- **A meal saved just after midnight from a screen opened just before it is stored on the day the screen showed**, which is right. For a moment Home still shows that day while its message already says "saved for yesterday"; then Home moves to the new day and the meal is one tap back.
- **Editing a meal inside the 10 seconds after saving it replaces the Undo for the first save.** The edit has no Undo of its own; to remove the meal, open it and delete it (which does have Undo).

- **A workout continued days after it started counts the whole span.** Time and calories run from the start to the last logged set, and the database has no place for breaks. Resume is offered only right after Finish, so this takes leaving a workout open for days and then logging another set. Typing your own calorie number, or deleting the workout, fixes it.
- **A fast second tap near the bottom of the workout list can land on Skip.** When a set is logged the rest bar appears at once, and the list scrolls the next set into view about a third of a second later. In between, the place where a lower row's check was is the bar. Nothing is lost, but that set is not logged and the rest is skipped. Seen by reading the code, not on a phone; it is on the phone list.
- **At 320 by 568 with the largest text size, the first "Start again" row is below the bottom bar on the Workouts tab**, so the 1-tap start needs a scroll there. It fits at the Fold's cover width with the largest text, and at 320 wide with normal text. Measured with the test font, which is wider than a phone's. One fix would be dropping the tab's own "Workouts" title at large text sizes.
- **The same workout or weigh-in written to the health store by two apps arrives twice.**
- **A session read from the health store uses the phone's current time zone for its day**, so one logged just after midnight before a clock change, or abroad, can land on the neighbouring day.
- **The health package writes the kind of data and the time range of each read to Android's system log**, never the values. The file picker writes file names there when something fails.
- **Memory during a large import is not measured on a phone.** On this computer the background work added about 240 MB for a three-year diary.
- **One call inside the iPhone app has no reason Apple allows, so the privacy manifest does not declare it.** device_info_plus, a library the health plugin needs, reads the phone's free and total disk space when health sync first reads; the health plugin wants only a device id from it and the disk numbers are thrown away. Apple's four allowed reasons for reading disk space are showing it to the user, acting on low space in a way the user sees, an optional bug report, and health research apps. None is true of Daybook. Apple may refuse the first upload over it. See the decision at the top.
- **Two libraries ship inside the iPhone app as their own frameworks with no privacy manifest and call functions Apple wants a reason for.** CI's build of 2026-12-04 listed what each binary calls: SQLite calls the file information functions and the disk space functions, and the barcode library calls one file information function (by reading its source, in code Daybook never reaches). By Apple's rule the app's manifest cannot cover another framework. A third framework without a manifest, a small helper library, calls none of them. The same listing confirmed the disk space call above inside the app itself. Whether Apple names any of these is not known until the first upload.
- **Google Play will ask for a health data declaration and a privacy policy address** on the store listing. The screen in the app covers only Health Connect's own link.
- **With "Same as yesterday" showing, your first saved meal's chip is cut off at the right edge of the screen.** Each chip carries the meal's name, item count and calories, so two do not fit side by side. A touch on the part that shows still logs the meal, so it stays 2 taps with no swipe, but you may not be able to read the whole name. In the local flutter tests (not on the emulator), whose letters are wider than a phone's, 136 dp of the chip shows at 400 dp wide (about "Flow tes" of "Flow test meal") and 80 dp at the Fold's cover width (about "Flow"). On a real phone more will probably show; that is not measured. It is on the phone list. Shorter chips, or the saved meals first, would be a change to the design and is yours to ask for.
- **Home did not fit its space for a moment, once, on the iPhone simulator.** On 2026-12-05 one device run reported that the message bar and the buttons under Home's list needed 115 points more height than they had. The same commit passed when run again, the Android emulator has never shown it, and the cause is not known. If you ever see a yellow and black striped edge at the bottom of Home, or the buttons pushed off the screen, that is this: put it in the friction log with what you had just done.
- **The device tests cannot count screens pushed**; the 3-tap cardio target's "no second screen" is proven in the local tests only.
- **The License page's list of Android libraries was checked against the app CI built on 2026-12-03.** That build showed Protocol Buffers inside the Health Connect client as well as the widget library, and CameraX's own build file says it includes libyuv; both are on the page now. One library is still not named: javax.inject, because no license file for it is on this computer and the shrunk app shows no trace of it.
- **One copyright line on the License page is not a word for word copy.** The Android build library's sources carry Oracle lines with different years in different files, and its own sources could not be read here, so the page says "Copyright (c) Oracle and/or its affiliates. All rights reserved." with no years.

## Test and CI results

On this computer, on the finished tree, on 2026-12-03:

- The analyzer reports no issues.
- 4,136 tests pass and 6 are skipped, run in three batches because this computer is short on memory (CI counts 4,137; every test file is in the batches, and the one extra was not traced). All 10 benchmark tests and the 92 tests of the Python data tools pass.
- Import and export on a made-up three-year diary (1.4 million nutrient rows): checking the file takes about 10 seconds, importing about 9, exporting about 14. The longest the screen stops responding is about 0.16 seconds. The import's background work adds about 240 MB of memory at its peak and the export under 100 MB. A phone will be slower, and none of this is measured on one.

On GitHub's CI, the same day. The work went to a branch first (phase-4-rest) and main was moved up to it only after these passed:

- Commit 3bee3dd, the last code change: tests and Android build passed (4,137 tests, 6 skipped, the 10 benchmarks and the 92 tool tests), and the iOS build passed with the widget inside the app.
- Commit 7766b5a, one commit earlier (the only change between the two is two entries on the License page): the device tests on an Android emulator and an iPhone simulator passed, running the food, weight, workout and cardio flows with their tap counts. The release app's permissions matched the allowed list exactly: internet, camera, notifications, the five health reads (weight, exercise, distance, calories burned, steps) and the app's own internal receiver permission. GitHub marks the two runs on this commit as failed, because it had no Mac runner free and cancelled their iOS build job before it started.
- Main, commit 753ea97, which holds all the code: all four jobs passed. That is the tests and Android build, the iOS build, and the device tests on the Android emulator and the iPhone simulator. The commits after it change only documents and add the hand-started TestFlight workflow.

On 2026-12-04, on the branch phase-4-leftovers, before main was moved:

- Commit 6395f60, the first version of the device flows for targets 2 and 4: all four jobs passed, with the six flows running on the Android emulator and the iPhone simulator.
- Commit 8ae12f2, the same flows after their review (the seeded rows are removed even when a flow fails): all four jobs passed again, on the emulator and the simulator, with 4,142 tests, 6 skipped, the 10 benchmarks and the 92 tool tests. One later commit on the branch changes only comments and two checks in a local test.
- The iOS build job now fails unless the app and the widget each carry their privacy manifest. It passed, and printed both.

On 2026-12-05:

- Main, commit b3109f4, which changed only documents: the device test on the Android emulator failed once, and the other three jobs passed. The saved meal flow read Home's list of meals in the same moment the "logged" message appeared, and on that run the list was a moment behind. The same code had passed on the emulator three times the day before. The flow now waits for the list, as it already waited for the message. This is a fault in the test's timing, not in the app.
- Branch phase-4-gate, commit 4b562f5 (the written offer and that fix): all four jobs passed.
- Commit 0119abf (the review fixes, among them an Undo in the device flows that waits for Home to drop the row): the tests and Android build, the iOS build and the Android emulator passed. The iPhone simulator failed once and passed when that one job was run again on the same commit. The failure was not a failed check: every flow ran to its end, and Flutter reported that Home's column of the list, the message bar and the three buttons was 115 points too tall for its space at some moment. Which moment is not known, and the cause was not found by reading the code. It has been seen once, on the simulator only. See "Known gaps".

The three areas CLAUDE.md says need tests before they are called done:

- Weight entry: `test/data/weight_data_test.dart`, `test/data/weight_reliability_test.dart`, `test/screens/weight_sheet_test.dart`, `test/screens/weight_tab_test.dart`, `test/speed/weight_speed_test.dart`, and on devices `integration_test/flows/weight_flow.dart`.
- Food logging: `test/data/food_data_test.dart`, `test/data/food_logging_test.dart`, `test/screens/food_entry_screen_test.dart`, `test/speed/food_speed_test.dart`, everything under `test/parser/`, and on devices `integration_test/flows/food_flow.dart` and `integration_test/flows/earlier_days_flow.dart`.
- Export and import: `test/data/export_import_test.dart`, `test/data/export_import_benchmark_test.dart`, `test/screens/settings_screen_test.dart` (a round trip through the screen), `test/platform/backup_files_test.dart`.

This was the first time health sync, the small privacy screen, the file picker and the link opener were built anywhere.

## Size

From the CI build of 2026-12-03. The app a phone downloads is one of the first three.

| Build | Size |
|---|---|
| Android, 64-bit ARM (most phones, the Z Fold 5) | 35.9 MB |
| Android, 32-bit ARM | 33.2 MB |
| Android, x86 64-bit | 37.5 MB |
| Android, all three in one file | 87.7 MB |

The iPhone app has no size yet: it needs a signed build.

The CI-built Android app was opened and read: it holds no Google Play services, Firebase, crash reporting or analytics library.

## Not finished

- MyFitnessPal import: skipped by Bart's decision in Phase 1.
- `integration_test/all_targets_test.dart` (plan row 8.4) was not written as its own file, because a second app start in the device tests costs minutes and makes the iPhone simulator run less steady. The device tests run from `integration_test/flows_test.dart`, one app start with six flows, and since 2026-12-04 they cover all six targets. For targets 2 and 4 the test writes a meal dated yesterday, a saved meal, and workouts dated yesterday and last week into the database before the app starts, then counts the taps: "Same as yesterday" and the saved meal are 2 taps each from Home, and Start on yesterday's and on last week's workout is 1 tap each from the Workouts tab. The saved meal is counted on a day with nothing logged yesterday, so its chip is first in the row (see "Known gaps" for the other case). All six also pass under flutter test in `test/speed/all_targets_test.dart`.
- The phone parser benchmark (plan section 7.3) was not written, and will not be in the form the plan gave. The plan said to run it with `flutter drive` with the phone plugged in. Flutter's device test commands (`flutter drive`, and `flutter test integration_test` on a device) uninstall the app when they finish, which would delete your diary. So parser speed on the phone is judged by feel (see the food entry checks), and no device test is ever run against your phone. Please do not run those commands on it yourself.
- `test/screens/units_switch_test.dart` from plan row 8.4 was not written as its own file. The units checks it called for are in the Settings screen tests: a workout set row, the cardio screen and the Goals screen each show the other unit after the switch.
- An install on the iPhone. The approved answer to open question 2 was that signing and TestFlight go into CI at the end of this phase and you do the Apple account steps by hand. The CI half is written as `.github/workflows/ios-testflight.yml`, started by hand, and your half is in `docs/ios-testflight.md`. None of it has been run, because it needs your Apple Developer account, and the first run will probably need a fix or two. Until then there is no way to put Daybook on the iPhone, so the gate's iPhone install cannot happen yet.
- The privacy manifest for the iPhone app is written but not proven against Apple. The app and the widget each carry one (`ios/Runner/PrivacyInfo.xcprivacy`, `ios/WeightWidget/PrivacyInfo.xcprivacy`), added to the Xcode project by hand and reviewed. Both say no tracking and no data collected. The app's declares UserDefaults for its own settings (the notifications library) and for the App Group shared with the widget; the widget's declares the App Group only. Two known holes are under "Known gaps": the disk space call, and two frameworks with no manifest that call such functions (a third calls none). Only an upload shows what Apple says.
- Everything under "To check on your phones".

## To check on your phones

The list follows phase-4-plan.md section 7.3, grouped by step.

Weight (step 1), on the Z Fold 5:
- Log a weight from Home with a stopwatch: tap Weight, type, tap Save. The target is under 5 seconds.
- Add the "Daybook weight" widget from the widget picker. It is blank until the app has run once.
- The widget shows the right text at its normal size and when shrunk to 2 by 1, in light and dark, and with the largest font size.
- Tap the widget with the app closed and with it in the background. It should open on the weight sheet. Time the closed case: the target is under about 1.5 seconds to the sheet.
- After a save, the widget shows the new weight.
- Reopen the app from Recents after swiping it away: the weight sheet should not open by itself.
- Fold and unfold with a number typed in the sheet: the number stays.
- TalkBack reads the widget once, as one button.

Food entry (step 2), on the Z Fold 5:
- From Home tap + Food, type "2 eggs and toast with butter", and watch the lines appear as you type. They should keep up with your typing, with no stutter.
- Tap a line, pick another food, and save. Type the same words another day: your pick should come first.
- Tap a line and change the amount. Only the numbers and unit in the text should change.
- Type something Daybook cannot know (a brand name, say). The line should say it was not found, and Save should ask you to fix it first.
- Fold and unfold, and rotate, with text typed and with the sheet open. Nothing typed should be lost.
- Close the screen with text typed: Home should offer Undo and bring the text back.
- With the largest font size, every line should wrap and nothing should be cut off.
- TalkBack reads each line as one item with its food, amount and calories.

Barcode scanning (step 2), on the Z Fold 5. None of this has run on a real camera yet:
- Tap Scan on the food entry screen. The phone should ask for the camera the first time, and only then.
- Refuse the camera once: plain words should say what to do, and "Type the number instead" should still work.
- Scan a product. It should appear as a line marked Scanned with the Open Food Facts credit, and the camera light in the status bar should go off when the screen closes.
- Scan the same product again in airplane mode: it should still be added.
- Scan something new in airplane mode: a message within about 10 seconds, and nothing added.
- Try a US product with a 12 digit barcode, and a small package with a short barcode (a can or a pack of gum). Tell me if either is not found when it is on openfoodfacts.org.
- Look at how the amount reads for products whose serving is written like "30 g" or "2 biscuits (25 g)".
- Fold and unfold while the camera is open.
- Type a not found food, tap its line, and use "Scan its barcode" there.
- On the cover screen with the largest font size and the keyboard up, scan something in airplane mode: the message should be readable in full or scroll with a visible scrollbar, the text box and Save should stay in view, and the totals should come back when the message goes.

Workouts (step 4), on the Z Fold 5:
- Make a routine: Workouts, + New routine, name it, + Add exercise, add three or four, Save. Drag one exercise to a new place and save again.
- Start the routine, log a few sets with one tap each, and finish. The next day, "Start again" should offer it with the same numbers.
- In the picker, type a name that is not there and create your own exercise. On the cover screen with the largest font size, the muscle names should wrap and none should be cut off.
- Open an exercise's detail. Under "About this exercise" the credit, the license address and the wger.de address should all be readable, and you should be able to select and copy the addresses.
- Rest alert: start a rest and tap "Alert me when rest ends". The phone should ask to allow notifications then, and never before. After you allow it the row should be gone.
- Rest alert timing, the important one: with the alert on, log a set with a 90 second rest, turn the screen off and leave the phone still on a table. Time how long after the 90 seconds "Rest done" arrives. Do it again with a 3 minute rest. Tell me both numbers.
- With Daybook open at the end of a rest, there should be a buzz and no notification left in the shade. Come back to the app after a rest ended in the background: the notification should go away.
- Does the "Rest done" notification vibrate, and how does its small icon look in the status bar?
- Turn Daybook's notifications off in the phone's settings, then start a rest: "Alert me when rest ends" should be back. Tap it: the phone either asks again or the app says notifications are turned off. Tell me which.
- Log two sets quickly, one right after the other, on rows near the bottom of the screen. Tell me if the second tap ever lands on Skip.
- Scroll the Workouts tab down, start a routine from there, finish it and tap Done: the tab should be back at the top with "Start again" in view. Do the same by switching to another tab and back.
- At the end of a rest the phone should buzz once. Tell me if the buzz is too weak to notice with the phone on a bench, and whether it still comes with touch vibration turned off in the phone's settings.
- On the running workout screen, the rest timer's buttons and the last "+ Add set" should sit clear of the phone's bottom bar, with button navigation and with gestures.

Cardio (step 5), on the Z Fold 5:
- Tap Cardio on Home. With a recent activity it should open with that activity named in the bar by Save, the cursor in Duration and the number pad up. Type 30, tap Next (Android) or the Distance field (iPhone), type 3.1, tap Save. Count your touches: 3. On the Fold's cover screen, tell me if Distance is hidden when the pad comes up.
- The first time, it should open with no keyboard and "Other..." in view. Pick an activity; the cursor should go to Duration.

Summary (step 6), on the Z Fold 5:
- Compare today's numbers with Home's. Tap a nutrient, tap a food, delete the meal, go back at once: "deleted, Undo" should follow you, and Undo should bring the meal back.

Settings, export and import (step 8), on the Z Fold 5:
- Export: save a backup to Files. Then Import that same file: the question should name the file, its date and its counts. Replace, and check your data is all there.
- Import a backup while a "Deleted, Undo" message from the Weight tab is still showing: the message should be gone, and nothing in the imported data should change.
- With a large diary, time Export and Import and watch for the screen freezing. Both should show words while they work.
- Start an import and swipe Daybook away while it says "Replacing your data". Open it again: the data should be all old or all new, never mixed.
- Settings, Meal slots: remove a slot, then Undo. The slot and its times should be back as they were.

Health sync (step 7), on the Z Fold 5. None of this has run on a phone:
- Turn sync on. Health Connect should list weight, exercise, distance, calories and steps. Untick Steps: weigh-ins should still arrive. Tap Health Connect's link to Daybook's privacy text: it should show a plain page and Back should return to Health Connect.
- After a workout recorded by your watch arrives, compare its calories with what the watch app shows. Tell me if Daybook's is higher.

About (step 8), on the Z Fold 5:
- Every link opens what it says. The License page scrolls to the end without stalling.
- Send feedback should open your mail app with the address and the subject filled in and nothing else.

Across the app, on the Z Fold 5:
- Time the very first start after installing: the food database unpacks once. Tell me how long the wait is and what you see meanwhile.
- Switch the phone to dark mode and look at each tab, a sheet and the food entry screen.
- With the keyboard up on the food entry screen and on the weight sheet, Save should be reachable without closing the keyboard. On the weight sheet, the number pad's own Save or Done key should save too.
- Dictate a meal with the microphone key. Tell me how the punctuation it adds is handled.
- Tap + Food on a day when you logged this meal yesterday and have a saved meal: is the row of chips ("Same as yesterday", then your saved meals) in view without scrolling, and how much of the first saved meal's chip can you read beside "Same as yesterday"? Look on the cover screen and on the inner screen. The 2-tap target depends on it.
- Export to a cloud drive (Google Drive in the save dialog), then import from it.

On the iPhone, once there is a signed build:
- Export and import through the Files app.
- Apple Health with real data: a weigh-in from the Health app or a smart scale, and a workout from a watch if you have one. A smart scale on either phone is worth a try.
- The rest alert: asked for only when you tap the row, and on time with the screen off.
- The installed size, from the App Store or TestFlight page. This can wait for Phase 6.

Weight (step 1), on the iPhone, once there is a signed build (see docs/ios-widget.md for the Apple Developer steps):
- The widget appears in the widget gallery, in the small and medium sizes.
- After a weigh-in the widget shows it. If it only ever shows "Daybook weight", the App Group is missing from one of the two provisioning profiles.
- A tap on the widget opens the weight sheet, with the app closed and with it in the background. If nothing happens, or an error appears, docs/ios-widget.md lists the two one-line fixes to try.
- The number pad on iPhone has no Save key, so Save is the button on the sheet.
