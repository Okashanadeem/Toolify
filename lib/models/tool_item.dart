import 'package:flutter/material.dart';

class ToolItem {
  const ToolItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.isAvailable = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isAvailable;
}

const List<ToolItem> appTools = [
  ToolItem(
    id: 'monthly_rate_list',
    title: 'Monthly Rate List',
    subtitle: 'Create, edit, delete & bulk upload items locally',
    icon: Icons.receipt_long_outlined,
    isAvailable: false,
  ),
  ToolItem(
    id: 'late_attendance_tracker',
    title: 'Late Attendance Tracker',
    subtitle: 'Month-based late student attendance tracking',
    icon: Icons.schedule_outlined,
    isAvailable: false,
  ),
];
