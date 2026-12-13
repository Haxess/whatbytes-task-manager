import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:whatbytes/core/theme/app_theme.dart';
import 'package:whatbytes/features/tasks/domain/entities/task.dart';
import 'package:whatbytes/features/tasks/presentation/widgets/empty_state.dart';
import 'package:whatbytes/features/tasks/presentation/widgets/task_tile.dart';

Task _t({
  String title = 'Task',
  DateTime? due,
  bool done = false,
  String description = '',
}) => Task(
  id: '1',
  title: title,
  description: description,
  dueDate: due ?? DateTime(2099, 1, 1),
  priority: TaskPriority.medium,
  isCompleted: done,
);

Widget _host(Widget child, {double textScale = 1}) => MaterialApp(
  theme: AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: Scaffold(body: child),
  ),
);

Widget _tile(Task t) =>
    TaskTile(task: t, onToggle: () {}, onTap: () {}, onDismissed: () {});

void main() {
  group('TaskTile', () {
    testWidgets('overdue unfinished task shows the OVERDUE badge', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_tile(_t(due: DateTime(2020, 1, 1)))));
      expect(find.text('OVERDUE'), findsOneWidget);
    });

    testWidgets('completed overdue task does not show OVERDUE', (tester) async {
      await tester.pumpWidget(
        _host(_tile(_t(due: DateTime(2020, 1, 1), done: true))),
      );
      expect(find.text('OVERDUE'), findsNothing);
    });

    testWidgets('future task does not show OVERDUE', (tester) async {
      await tester.pumpWidget(_host(_tile(_t())));
      expect(find.text('OVERDUE'), findsNothing);
    });

    testWidgets('due time is displayed when set, hidden for date-only', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(_tile(_t(due: DateTime(2099, 1, 1, 17, 30)))),
      );
      expect(find.textContaining('5:30 PM'), findsOneWidget);
      await tester.pumpWidget(_host(_tile(_t(due: DateTime(2099, 1, 1)))));
      expect(find.textContaining('AM'), findsNothing);
      expect(find.textContaining('PM'), findsNothing);
    });

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets(
        '500-char title + overdue badge at ${scale}x text: no overflow',
        (tester) async {
          tester.view.physicalSize = const Size(320 * 3, 640 * 3);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            _host(
              _tile(
                _t(
                  title: 'W' * 500,
                  description: 'D' * 500,
                  due: DateTime(2020, 1, 1, 23, 59),
                ),
              ),
              textScale: scale,
            ),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('empty title still renders', (tester) async {
      await tester.pumpWidget(_host(_tile(_t(title: ''))));
      expect(tester.takeException(), isNull);
    });
  });

  group('EmptyState', () {
    testWidgets('does not overflow in a very short viewport (keyboard open)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(
            height: 120,
            child: EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No tasks match',
              subtitle: 'Try a different search or clear your filters.',
              actionLabel: 'Clear filters',
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('huge text scale on a tiny screen does not overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(240, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          const EmptyState(
            icon: Icons.search_off_rounded,
            title: 'No tasks match',
            subtitle: 'Try a different search or clear your filters.',
            actionLabel: 'Clear filters',
          ),
          textScale: 3,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('action button fires its callback', (tester) async {
      var n = 0;
      await tester.pumpWidget(
        _host(
          EmptyState(
            icon: Icons.search_off_rounded,
            title: 't',
            subtitle: 's',
            actionLabel: 'Go',
            onAction: () => n++,
          ),
        ),
      );
      await tester.tap(find.text('Go'));
      expect(n, 1);
    });
  });
}
