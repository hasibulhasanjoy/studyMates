import 'package:flutter/material.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../widgets/placeholder_screen.dart';
import 'app_routes.dart';

class AppDestination {
  const AppDestination({
    required this.label,
    required this.path,
    required this.iconOutlined,
    required this.iconFilled,
    required this.showsMiniTimerBar,
    required this.builder,
  });
  final String label;
  final String path;
  final IconData iconOutlined;
  final IconData iconFilled;
  final bool showsMiniTimerBar;
  final WidgetBuilder builder;
}

final List<AppDestination> appDestinations = [
  AppDestination(
    label: AppNavLabels.today,
    path: AppRoutes.today,
    iconOutlined: Symbols.today,
    iconFilled: Symbols.today_rounded,
    showsMiniTimerBar: false,
    builder: (_) => const PlaceholderScreen(
      title: 'Today',
      ownerTicket: 'T-14',
      showSettingsAction: true,
    ),
  ),
  AppDestination(
    label: AppNavLabels.log,
    path: AppRoutes.log,
    iconOutlined: Symbols.list_alt,
    iconFilled: Symbols.list_alt_rounded,
    showsMiniTimerBar: true,
    builder: (_) => const PlaceholderScreen(
      title: 'Log',
      ownerTicket: 'T-19',
      showSettingsAction: true,
    ),
  ),
  AppDestination(
    label: AppNavLabels.stats,
    path: AppRoutes.stats,
    iconOutlined: Symbols.bar_chart,
    iconFilled: Symbols.bar_chart_rounded,
    showsMiniTimerBar: true,
    builder: (_) => const PlaceholderScreen(
      title: 'Stats',
      ownerTicket: 'T-28',
      showSettingsAction: true,
    ),
  ),
];
