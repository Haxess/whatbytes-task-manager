import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_filter.dart';
import '../bloc/task_list_bloc.dart';
import '../bloc/task_list_event.dart';
import '../bloc/task_list_state.dart';
import '../utils/task_grouping.dart';
import '../widgets/empty_state.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/task_tile.dart';
import 'task_form_page.dart';

class TaskListPage extends StatelessWidget {
  const TaskListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () =>
            Navigator.of(context).push(TaskFormPage.route(context)),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      // With large text the header can get tall; cap it to part of the
      // screen and let it scroll so the page never overflows.
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * 0.6,
              ),
              child: const SingleChildScrollView(child: _Header()),
            ),
            const Expanded(child: _TaskBody()),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  Future<void> _openFilters(BuildContext context) async {
    final bloc = context.read<TaskListBloc>();
    final result = await showModalBottomSheet<TaskFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FilterSheet(initial: bloc.state.filter),
    );
    if (result != null) bloc.add(TaskFilterChanged(result));
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final authBloc = context.read<AuthBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can log back in any time.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) authBloc.add(const AuthSignOutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = width > 760 ? (width - 720) / 2 : AppSpacing.lg;

    return Stack(
      children: [
        Positioned.fill(
          bottom: 24,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primaryDeep, AppColors.primary],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              AppSpacing.md,
              horizontalPad,
              4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              DateFormat('EEEE, d MMM').format(DateTime.now()),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const Text(
                            'My tasks',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.7,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Material(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: const CircleBorder(),
                      child: IconButton(
                        onPressed: () => _confirmLogout(context),
                        tooltip: 'Log out',
                        color: Colors.white,
                        icon: const Icon(Icons.logout_rounded, size: 20),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                const _ProgressStrip(),
                const SizedBox(height: AppSpacing.lg),
                _SearchFilterPill(onOpenFilters: () => _openFilters(context)),
                const _SyncNotice(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Shown while any change is saved only on this device, e.g. offline or
/// before the server confirms it. Disappears once everything has synced.
class _SyncNotice extends StatelessWidget {
  const _SyncNotice();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<TaskListBloc, TaskListState, bool>(
      selector: (state) => state.hasUnsyncedChanges,
      builder: (context, unsynced) => AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        child: !unsynced
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Saved on this device. Will sync when you're online.",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _ProgressStrip extends StatelessWidget {
  const _ProgressStrip();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TaskListBloc, TaskListState>(
      buildWhen: (p, c) =>
          p.allTasks.length != c.allTasks.length ||
          p.pendingCount != c.pendingCount,
      builder: (context, state) {
        final total = state.allTasks.length;
        final pending = state.pendingCount;
        final done = total - pending;
        final ratio = total == 0 ? 0.0 : done / total;
        final percent = (ratio * 100).round();

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '$pending to do  ·  $done done',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$percent%',
                    style: const TextStyle(
                      color: AppColors.onPrimaryContainer,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  height: 6,
                  width: double.infinity,
                  color: Colors.white.withValues(alpha: 0.20),
                  alignment: Alignment.centerLeft,
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    widthFactor: ratio,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.secondaryBright,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SearchFilterPill extends StatefulWidget {
  const _SearchFilterPill({required this.onOpenFilters});

  final VoidCallback onOpenFilters;

  @override
  State<_SearchFilterPill> createState() => _SearchFilterPillState();
}

class _SearchFilterPillState extends State<_SearchFilterPill> {
  final _controller = TextEditingController();
  Timer? _debounce;

  void _onChanged(String value) {
    _debounce?.cancel();
    final bloc = context.read<TaskListBloc>();
    if (value.isEmpty) {
      bloc.add(const TaskSearchChanged(''));
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 250),
      () => bloc.add(TaskSearchChanged(value)),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<TaskListBloc, TaskListState>(
      listenWhen: (p, c) => p.query != c.query,
      listener: (context, state) {
        if (state.query.isEmpty && _controller.text.isNotEmpty) {
          _controller.clear();
        }
      },
      child: Container(
        height: 50,
        padding: const EdgeInsets.only(left: 16, right: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, color: AppColors.muted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 14.5, color: AppColors.ink),
                decoration: const InputDecoration(
                  hintText: 'Search tasks',
                  hintStyle: TextStyle(color: AppColors.subtle, fontSize: 14.5),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            BlocSelector<TaskListBloc, TaskListState, bool>(
              selector: (state) => state.query.isNotEmpty,
              builder: (context, hasQuery) {
                if (!hasQuery) return const SizedBox.shrink();
                return IconButton(
                  onPressed: () {
                    _debounce?.cancel();
                    _controller.clear();
                    context.read<TaskListBloc>().add(
                      const TaskSearchChanged(''),
                    );
                  },
                  tooltip: 'Clear search',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.muted,
                  ),
                );
              },
            ),
            BlocSelector<TaskListBloc, TaskListState, bool>(
              selector: (state) => state.filter.isActive,
              builder: (context, active) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Material(
                    color: active ? AppColors.primarySoft : AppColors.field,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: widget.onOpenFilters,
                      child: SizedBox(
                        width: 34,
                        height: 34,
                        child: Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: active ? AppColors.primary : AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                  if (active)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.surface,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskBody extends StatelessWidget {
  const _TaskBody();

  void _delete(BuildContext context, Task task) {
    final bloc = context.read<TaskListBloc>();
    bloc.add(TaskDeleted(task));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('"${task.title}" deleted'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.secondaryBright,
            onPressed: () => bloc.add(TaskRestored(task)),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TaskListBloc, TaskListState>(
      listenWhen: (prev, curr) =>
          prev.errorMessage != curr.errorMessage &&
          curr.errorMessage != null &&
          curr.status != TaskListStatus.failure,
      listener: (context, state) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
      },
      builder: (context, state) {
        if (state.status == TaskListStatus.loading && state.allTasks.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == TaskListStatus.failure) {
          return EmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load your tasks",
            subtitle: state.errorMessage ?? 'Please try again.',
            actionLabel: 'Retry',
            onAction: () => context.read<TaskListBloc>().add(
              const TaskListSubscriptionRequested(),
            ),
          );
        }
        if (state.allTasks.isEmpty) {
          return const EmptyState(
            icon: Icons.task_alt_rounded,
            title: 'Nothing on your plate',
            subtitle: 'Tap the + button to add your first task.',
          );
        }

        final visible = state.visibleTasks;
        if (visible.isEmpty) {
          return EmptyState(
            icon: Icons.search_off_rounded,
            title: 'No tasks match',
            subtitle: 'Try a different search or clear your filters.',
            actionLabel: 'Clear filters',
            onAction: () {
              context.read<TaskListBloc>()
                ..add(const TaskFilterChanged(TaskFilter()))
                ..add(const TaskSearchChanged(''));
            },
          );
        }

        final items = <Object>[];
        for (final entry in groupTasks(visible)) {
          items
            ..add(_GroupSection(entry.key, entry.value.length))
            ..addAll(entry.value);
        }

        final width = MediaQuery.sizeOf(context).width;
        final side = width > 760 ? (width - 720) / 2 : AppSpacing.lg;
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(side, AppSpacing.md, side, 96),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            if (item is _GroupSection) {
              final isPast = item.group == DueGroup.past;
              return Padding(
                padding: const EdgeInsets.fromLTRB(4, AppSpacing.lg, 4, 6),
                child: Row(
                  children: [
                    Text(
                      item.group.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: isPast ? AppColors.dangerInk : AppColors.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isPast
                            ? AppColors.dangerSoft
                            : AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${item.count}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: isPast ? AppColors.dangerInk : AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            final task = item as Task;
            return TaskTile(
              key: ValueKey(task.id),
              task: task,
              onToggle: () =>
                  context.read<TaskListBloc>().add(TaskToggled(task)),
              onTap: () =>
                  Navigator.of(context)
                      .push(TaskFormPage.route(context, task: task)),
              onDismissed: () => _delete(context, task),
            );
          },
        );
      },
    );
  }
}

class _GroupSection {
  const _GroupSection(this.group, this.count);

  final DueGroup group;
  final int count;
}
