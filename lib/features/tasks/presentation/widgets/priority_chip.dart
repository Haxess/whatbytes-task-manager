import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/task.dart';

extension TaskPriorityColor on TaskPriority {
  Color get color => switch (this) {
    TaskPriority.high => AppColors.priorityHigh,
    TaskPriority.medium => AppColors.priorityMedium,
    TaskPriority.low => AppColors.priorityLow,
  };

  Color get inkColor => switch (this) {
    TaskPriority.high => AppColors.priorityHighInk,
    TaskPriority.medium => AppColors.priorityMediumInk,
    TaskPriority.low => AppColors.priorityLowInk,
  };

  Color get backgroundColor => switch (this) {
    TaskPriority.high => AppColors.priorityHighBg,
    TaskPriority.medium => AppColors.priorityMediumBg,
    TaskPriority.low => AppColors.priorityLowBg,
  };
}

class PriorityChip extends StatelessWidget {
  const PriorityChip(this.priority, {super.key});

  final TaskPriority priority;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: priority.backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        priority.label,
        style: TextStyle(
          color: priority.inkColor,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
