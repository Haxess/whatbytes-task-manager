import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:whatbytes/core/result.dart';
import 'package:whatbytes/core/theme/app_theme.dart';
import 'package:whatbytes/core/widgets/app_logo.dart';
import 'package:whatbytes/features/auth/presentation/pages/welcome_page.dart';
import 'package:whatbytes/features/tasks/domain/entities/task.dart';
import 'package:whatbytes/features/tasks/domain/entities/task_filter.dart';
import 'package:whatbytes/features/tasks/domain/usecases/task_usecases.dart';
import 'package:whatbytes/features/tasks/presentation/cubit/task_form_cubit.dart';
import 'package:whatbytes/features/tasks/presentation/pages/task_form_page.dart';
import 'package:whatbytes/features/tasks/presentation/widgets/filter_sheet.dart';
import 'package:whatbytes/features/tasks/presentation/widgets/priority_chip.dart';
import 'package:whatbytes/features/tasks/presentation/widgets/task_tile.dart';

class _MockAddTask extends Mock implements AddTask {}

class _MockUpdateTask extends Mock implements UpdateTask {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      Task(
        id: 'fallback',
        title: 'fallback',
        description: '',
        dueDate: DateTime(2026, 1, 1),
        priority: TaskPriority.medium,
      ),
    );
  });

  testWidgets('PriorityChip shows the priority label', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PriorityChip(TaskPriority.high))),
    );
    expect(find.text('High'), findsOneWidget);
  });

  testWidgets('TaskTile shows the title, description, and toggles on tap', (
    tester,
  ) async {
    var toggled = false;
    final task = Task(
      id: '1',
      title: 'Deliver parcel',
      description: 'Leave at reception desk',
      dueDate: DateTime(2030, 1, 1),
      priority: TaskPriority.low,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: TaskTile(
            task: task,
            onToggle: () => toggled = true,
            onTap: () {},
            onDismissed: () {},
          ),
        ),
      ),
    );

    expect(find.text('Deliver parcel'), findsOneWidget);
    expect(find.text('Leave at reception desk'), findsOneWidget);
    await tester.tap(find.byType(AnimatedContainer));
    expect(toggled, isTrue);
  });

  testWidgets('WelcomePage renders editorial preview and triggers callbacks', (
    tester,
  ) async {
    var started = false;
    var loggedIn = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: WelcomePage(
          onGetStarted: () => started = true,
          onLogin: () => loggedIn = true,
        ),
      ),
    );

    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('Get things done.'), findsOneWidget);
    expect(find.text('Deliver order #1042'), findsOneWidget);

    await tester.ensureVisible(find.text('Get started'));
    await tester.tap(find.text('Get started'));
    expect(started, isTrue);

    await tester.ensureVisible(find.text('I already have an account'));
    await tester.tap(find.text('I already have an account'));
    expect(loggedIn, isTrue);
  });

  testWidgets('FilterSheet updates and returns selected filters', (
    tester,
  ) async {
    TaskFilter? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showModalBottomSheet<TaskFilter>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const FilterSheet(
                    initial: TaskFilter(
                      priority: TaskPriority.low,
                      status: TaskStatusFilter.pending,
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('High'));
    await tester.tap(find.text('Completed'));
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();

    expect(
      result,
      const TaskFilter(
        priority: TaskPriority.high,
        status: TaskStatusFilter.completed,
      ),
    );
  });

  testWidgets(
    'TaskFormPage in edit mode picks quick date, updates priority, and saves',
    (tester) async {
      final addTask = _MockAddTask();
      final updateTask = _MockUpdateTask();
      when(() => updateTask('u1', any()))
          .thenAnswer((_) async => const Ok<void>(null));

      final existing = Task(
        id: 't1',
        title: 'Submit Q4 invoice',
        description: 'Include PDF receipt',
        dueDate: DateTime(2020, 1, 1),
        priority: TaskPriority.medium,
        isCompleted: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<TaskFormCubit>(
            create: (_) => TaskFormCubit(
              userId: 'u1',
              addTask: addTask,
              updateTask: updateTask,
            ),
            child: TaskFormPage(task: existing, onDelete: () {}),
          ),
        ),
      );

      expect(find.text('Edit task'), findsOneWidget);
      expect(find.text('Update task details'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Save changes'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);

      await tester.ensureVisible(find.text('Tomorrow'));
      await tester.tap(find.text('Tomorrow'));
      await tester.pumpAndSettle();
      expect(find.text('Overdue'), findsNothing);

      await tester.ensureVisible(find.text('High'));
      await tester.tap(find.text('High'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      final captured = verify(() => updateTask('u1', captureAny())).captured;
      final saved = captured.single as Task;
      expect(saved.isCompleted, isFalse);
      expect(saved.priority, TaskPriority.high);
      expect(saved.title, 'Submit Q4 invoice');
    },
  );

  testWidgets('TaskFormPage in edit mode confirms before deleting', (
    tester,
  ) async {
    var deleted = false;
    final existing = Task(
      id: 't1',
      title: 'Submit Q4 invoice',
      description: '',
      dueDate: DateTime(2030, 1, 1),
      priority: TaskPriority.high,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<TaskFormCubit>(
          create: (_) => TaskFormCubit(
            userId: 'u1',
            addTask: _MockAddTask(),
            updateTask: _MockUpdateTask(),
          ),
          child: TaskFormPage(task: existing, onDelete: () => deleted = true),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Delete task'));
    await tester.pumpAndSettle();
    expect(find.text('Delete task?'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
  });

  testWidgets(
    'TaskFormPage in add mode renders quick-capture layout and adds task',
    (tester) async {
      final addTask = _MockAddTask();
      final updateTask = _MockUpdateTask();
      when(() => addTask('u1', any()))
          .thenAnswer((_) async => const Ok<void>(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<TaskFormCubit>(
            create: (_) => TaskFormCubit(
              userId: 'u1',
              addTask: addTask,
              updateTask: updateTask,
            ),
            child: const TaskFormPage(),
          ),
        ),
      );

      expect(find.text('New task'), findsOneWidget);
      expect(find.text('What needs to get done?'), findsOneWidget);
      expect(find.text('Custom date'), findsOneWidget);
      expect(find.text('Add task'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'Deliver order #1042',
      );
      await tester.enterText(
        find.byType(TextFormField).last,
        'Call customer upon arrival',
      );

      await tester.ensureVisible(find.text('Tomorrow'));
      await tester.tap(find.text('Tomorrow'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('High'));
      await tester.tap(find.text('High'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add task'));
      await tester.pumpAndSettle();

      final captured = verify(() => addTask('u1', captureAny())).captured;
      final added = captured.single as Task;
      expect(added.title, 'Deliver order #1042');
      expect(added.description, 'Call customer upon arrival');
      expect(added.priority, TaskPriority.high);
      expect(added.isCompleted, isFalse);
    },
  );
}
