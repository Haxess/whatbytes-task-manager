import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/task.dart';
import '../bloc/task_list_bloc.dart';
import '../bloc/task_list_event.dart';
import '../cubit/task_form_cubit.dart';
import '../widgets/priority_chip.dart';

/// One screen for both "New task" (quick-capture layout) and "Edit task".
class TaskFormPage extends StatefulWidget {
  const TaskFormPage({super.key, this.task, this.onDelete});

  final Task? task;
  final VoidCallback? onDelete;

  /// Builds the route with its own [TaskFormCubit] for the signed-in user.
  static Route<void> route(BuildContext context, {Task? task}) {
    final uid = context.read<AuthBloc>().state.user!.uid;
    TaskListBloc? listBloc;
    try {
      listBloc = context.read<TaskListBloc>();
    } catch (_) {
      listBloc = null;
    }

    return MaterialPageRoute<void>(
      builder: (_) => BlocProvider<TaskFormCubit>(
        create: (_) => createTaskFormCubit(uid),
        child: TaskFormPage(
          task: task,
          onDelete: task != null && listBloc != null
              ? () => listBloc!.add(TaskDeleted(task))
              : null,
        ),
      ),
    );
  }

  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late DateTime _dueDate;
  TimeOfDay? _dueTime;
  late TaskPriority _priority;

  bool get _isEdit => widget.task != null;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _title = TextEditingController(text: task?.title ?? '');
    _description = TextEditingController(text: task?.description ?? '');
    _dueDate = task != null ? dateOnly(task.dueDate) : dateOnly(DateTime.now());
    if (task != null && hasDueTime(task.dueDate)) {
      _dueTime = TimeOfDay.fromDateTime(task.dueDate);
    }
    _priority = task?.priority ?? TaskPriority.medium;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = dateOnly(DateTime.now());
    // Today onwards; an existing task that is already overdue keeps its
    // own date selectable so editing it doesn't force a new date.
    final earliest = _dueDate.isBefore(today) ? _dueDate : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: earliest,
      lastDate: DateTime(today.year + 5),
    );
    if (picked != null) setState(() => _dueDate = dateOnly(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) setState(() => _dueTime = picked);
  }

  DateTime get _dueDateTime => _dueTime == null
      ? _dueDate
      : DateTime(
          _dueDate.year,
          _dueDate.month,
          _dueDate.day,
          _dueTime!.hour,
          _dueTime!.minute,
        );

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('"${widget.task!.title}" will be permanently removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) {
      widget.onDelete?.call();
      Navigator.of(context).pop();
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<TaskFormCubit>().submit(
      existing: widget.task,
      title: _title.text,
      description: _description.text,
      dueDate: _dueDateTime,
      priority: _priority,
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final tomorrow = dateOnly(today.add(const Duration(days: 1)));
    final nextWeek = dateOnly(today.add(const Duration(days: 7)));

    return BlocConsumer<TaskFormCubit, TaskFormState>(
      listener: (context, state) {
        if (state.status == TaskFormStatus.success) {
          Navigator.of(context).pop();
        } else if (state.status == TaskFormStatus.failure) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text(state.errorMessage ?? 'Could not save.')),
            );
        }
      },
      builder: (context, state) {
        final saving = state.status == TaskFormStatus.submitting;
        return Scaffold(
          appBar: AppBar(
            leadingWidth: 64,
            leading: Center(
              child: Material(
                color: AppColors.field,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      _isEdit ? Icons.arrow_back_rounded : Icons.close_rounded,
                      size: 21,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
            ),
            title: Text(_isEdit ? 'Edit task' : 'New task'),
            actions: [
              if (_isEdit && widget.onDelete != null)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Material(
                    color: AppColors.dangerSoft.withValues(alpha: 0.65),
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: saving ? null : _confirmDelete,
                      tooltip: 'Delete task',
                      color: AppColors.danger,
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    ),
                  ),
                ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(
                height: 1,
                thickness: 1,
                color: AppColors.hairline,
              ),
            ),
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: AppColors.background,
              border: Border(top: BorderSide(color: AppColors.hairline)),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.xl,
                  AppSpacing.lg,
                ),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: FilledButton(
                      onPressed: saving ? null : _save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                      ),
                      child: saving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : _isEdit
                          ? const Text('Save changes')
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_rounded, size: 20),
                                SizedBox(width: 6),
                                Text('Add task'),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.xl,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Form(
                    key: _formKey,
                    child: _TaskFormBody(
                      isEdit: _isEdit,
                      titleController: _title,
                      descriptionController: _description,
                      dueDate: _dueDate,
                      dueTime: _dueTime,
                      onPickTime: _pickTime,
                      onClearTime: () => setState(() => _dueTime = null),
                      today: today,
                      tomorrow: tomorrow,
                      nextWeek: nextWeek,
                      isCompleted: widget.task?.isCompleted ?? false,
                      priority: _priority,
                      onPickDate: _pickDate,
                      onSelectDate: (d) => setState(() => _dueDate = d),
                      onSelectPriority: (p) => setState(() => _priority = p),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Unified top-aligned capture layout shared by "New task" and "Edit task".
class _TaskFormBody extends StatelessWidget {
  const _TaskFormBody({
    required this.isEdit,
    required this.titleController,
    required this.descriptionController,
    required this.dueDate,
    required this.dueTime,
    required this.onPickTime,
    required this.onClearTime,
    required this.today,
    required this.tomorrow,
    required this.nextWeek,
    required this.isCompleted,
    required this.priority,
    required this.onPickDate,
    required this.onSelectDate,
    required this.onSelectPriority,
  });

  final bool isEdit;
  final TextEditingController titleController;
  final TextEditingController descriptionController;
  final DateTime dueDate;
  final TimeOfDay? dueTime;
  final VoidCallback onPickTime;
  final VoidCallback onClearTime;
  final DateTime today;
  final DateTime tomorrow;
  final DateTime nextWeek;
  final bool isCompleted;
  final TaskPriority priority;
  final VoidCallback onPickDate;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<TaskPriority> onSelectPriority;

  @override
  Widget build(BuildContext context) {
    final isPreset =
        dueDate == today || dueDate == tomorrow || dueDate == nextWeek;
    final dueAt = dueTime == null
        ? dueDate
        : DateTime(
            dueDate.year,
            dueDate.month,
            dueDate.day,
            dueTime!.hour,
            dueTime!.minute,
          );
    final overdue = isEdit && !isCompleted && isOverdue(dueAt);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isEdit ? 'Update task details' : 'What needs to get done?',
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isEdit
              ? 'Adjust your task, schedule, or priority.'
              : 'Capture your next gig or task in seconds.',
          style: const TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              TextFormField(
                controller: titleController,
                autofocus: !isEdit,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                maxLength: TaskLimits.title,
                validator: (v) => Validators.required(v, field: 'Title'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
                decoration: const InputDecoration(
                  hintText: 'e.g. Deliver order #1042',
                  counterText: '',
                  filled: false,
                  contentPadding: EdgeInsets.fromLTRB(16, 16, 16, 14),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                ),
              ),
              const Divider(height: 1, thickness: 1, color: AppColors.hairline),
              TextFormField(
                controller: descriptionController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 3,
                maxLines: 6,
                maxLength: TaskLimits.description,
                // Only show the counter when the limit is close.
                buildCounter:
                    (
                      context, {
                      required currentLength,
                      required isFocused,
                      required maxLength,
                    }) => currentLength > maxLength! - 500
                    ? Text('$currentLength / $maxLength')
                    : null,
                style: const TextStyle(
                  fontSize: 14.5,
                  color: AppColors.ink,
                  height: 1.45,
                ),
                decoration: const InputDecoration(
                  hintText: 'Add details, links, or notes (optional)',
                  filled: false,
                  contentPadding: EdgeInsets.fromLTRB(16, 14, 16, 16),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const _FieldLabel('Schedule'),
        Row(
          children: [
            Expanded(
              child: _ScheduleCard(
                label: 'Today',
                selected: dueDate == today,
                onTap: () => onSelectDate(today),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ScheduleCard(
                label: 'Tomorrow',
                selected: dueDate == tomorrow,
                onTap: () => onSelectDate(tomorrow),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ScheduleCard(
                label: 'Next week',
                selected: dueDate == nextWeek,
                onTap: () => onSelectDate(nextWeek),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ScheduleCard(
                label: 'Custom date',
                icon: Icons.calendar_today_rounded,
                selected: !isPreset,
                onTap: onPickDate,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!isPreset)
              Material(
                color: AppColors.field,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: const BorderSide(color: AppColors.hairline),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onPickDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.event_rounded,
                          size: 15,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          DateFormat('EEE, d MMM yyyy').format(dueDate),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Material(
              color: AppColors.field,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: const BorderSide(color: AppColors.hairline),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: onPickTime,
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: 12,
                    right: 12,
                    top: 6,
                    bottom: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        dueTime == null ? 'Add time' : dueTime!.format(context),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.muted,
                        ),
                      ),
                      if (dueTime != null) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: onClearTime,
                          child: const Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (overdue) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Overdue',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dangerInk,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        const _FieldLabel('Priority'),
        _PrioritySelectorRow(selected: priority, onSelect: onSelectPriority),
      ],
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.10)
          : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? AppColors.primary : AppColors.muted,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.primary : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrioritySelectorRow extends StatelessWidget {
  const _PrioritySelectorRow({required this.selected, required this.onSelect});

  final TaskPriority selected;
  final ValueChanged<TaskPriority> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < TaskPriority.values.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                right: i < TaskPriority.values.length - 1 ? 10 : 0,
              ),
              child: _PriorityOptionPill(
                priority: TaskPriority.values[i],
                selected: selected == TaskPriority.values[i],
                onTap: () => onSelect(TaskPriority.values[i]),
              ),
            ),
          ),
      ],
    );
  }
}

class _PriorityOptionPill extends StatelessWidget {
  const _PriorityOptionPill({
    required this.priority,
    required this.selected,
    required this.onTap,
  });

  final TaskPriority priority;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? priority.backgroundColor.withValues(alpha: 0.55)
          : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? priority.color : AppColors.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.flag_rounded, size: 17, color: priority.color),
              const SizedBox(width: 6),
              Text(
                priority.label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? priority.inkColor : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: AppSpacing.sm),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: AppColors.muted,
        ),
      ),
    );
  }
}
