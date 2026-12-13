import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../domain/entities/task.dart';
import 'priority_chip.dart';

class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onTap,
    required this.onDismissed,
  });

  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final overdue = !task.isCompleted && isOverdue(task.dueDate);
    final hasDescription = task.description.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Dismissible(
        key: ValueKey(task.id),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => onDismissed(),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: AppSpacing.xl),
          decoration: BoxDecoration(
            color: AppColors.danger,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
        ),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: task.isCompleted ? 0.65 : 1,
          child: Material(
            color: overdue ? AppColors.dangerSoft : AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: overdue
                  ? BorderSide(
                      color: AppColors.dangerInk.withValues(alpha: 0.45),
                      width: 1.4,
                    )
                  : BorderSide(color: AppColors.border.withValues(alpha: 0.65)),
            ),
            elevation: 0.5,
            shadowColor: AppColors.ink.withValues(alpha: 0.08),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CheckCircle(done: task.isCompleted, onTap: onToggle),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  task.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    height: 1.3,
                                    color: task.isCompleted
                                        ? AppColors.muted
                                        : AppColors.ink,
                                    decoration: task.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              PriorityChip(task.priority),
                            ],
                          ),
                          if (hasDescription) ...[
                            const SizedBox(height: 4),
                            Text(
                              task.description.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          // Wrap, not Row: on narrow screens or large text the
                          // OVERDUE badge drops to the next line instead of
                          // overflowing.
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            runSpacing: 4,
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 13,
                                color: overdue
                                    ? AppColors.dangerInk
                                    : AppColors.muted,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                hasDueTime(task.dueDate)
                                    ? DateFormat('d MMM yyyy, h:mm a')
                                          .format(task.dueDate)
                                    : DateFormat('d MMM yyyy')
                                          .format(task.dueDate),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: overdue
                                      ? AppColors.dangerInk
                                      : AppColors.muted,
                                ),
                              ),
                              if (overdue) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.dangerInk,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'OVERDUE',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                              if (task.isPendingSync) ...[
                                const SizedBox(width: 8),
                                const Tooltip(
                                  message:
                                      'Saved on this device, not synced yet',
                                  child: Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 14,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckCircle extends StatelessWidget {
  const _CheckCircle({required this.done, required this.onTap});

  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(right: 2, top: 1, bottom: 4),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? AppColors.secondary : Colors.transparent,
            border: Border.all(
              color: done ? AppColors.secondary : AppColors.border,
              width: 2,
            ),
          ),
          child: done
              ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}
