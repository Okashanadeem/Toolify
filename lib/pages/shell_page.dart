import 'package:flutter/material.dart';
import '../models/tool_item.dart';
import '../widgets/app_sidebar.dart';
import 'about_page.dart';
import 'home_page.dart';

class ShellPage extends StatefulWidget {
  const ShellPage({super.key});

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  AppDestination _destination = AppDestination.home;

  void _handleSelectTool(ToolItem tool) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${tool.title} will be added in the next phase.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAbout = _destination == AppDestination.about;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAbout ? 'About Developer' : 'My Tools'),
        centerTitle: false,
      ),
      drawer: AppSidebar(
        currentDestination: _destination,
        onSelectDestination: (destination) {
          setState(() => _destination = destination);
        },
        onSelectTool: _handleSelectTool,
      ),
      body: isAbout
          ? const AboutPage()
          : HomePage(
              onSelectTool: _handleSelectTool,
              onOpenAbout: () {
                setState(() => _destination = AppDestination.about);
              },
            ),
    );
  }
}
