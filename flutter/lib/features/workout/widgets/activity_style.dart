import 'package:flutter/material.dart';

import '../../../domain/plan.dart';
import '../../../theme.dart';

Color activityColor(BuildContext context, ActivityType? type) {
  switch (type) {
    case ActivityType.rest:
      return context.apexColors.rest;
    case ActivityType.learning:
      return context.apexColors.learning;
    case ActivityType.exercise:
    case null:
      return Theme.of(context).colorScheme.primary;
  }
}

String activityLabel(ActivityType type) => switch (type) {
  ActivityType.exercise => 'Exercise',
  ActivityType.rest => 'Rest',
  ActivityType.learning => 'Learning',
};

IconData activityIcon(ActivityType type) => switch (type) {
  ActivityType.exercise => Icons.fitness_center,
  ActivityType.rest => Icons.coffee_outlined,
  ActivityType.learning => Icons.menu_book_outlined,
};

const tabularFigures = [FontFeature.tabularFigures()];
