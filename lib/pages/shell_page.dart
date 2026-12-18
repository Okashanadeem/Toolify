import 'package:flutter/material.dart';
import '../features/monthly_rate_list/presentation/rate_list_home_page.dart';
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
  String? _activeToolId;

  void _handleSelectTool(ToolItem tool) {
    if (tool.id == 'monthly_rate_list') {
      setState(() {
        _activeToolId = tool.id;
      });
      return;
    }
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
    final isRateList = _activeToolId == 'monthly_rate_list' && !isAbout;

    String title = 'My Tools';
    if (isAbout) {
      title = 'About Developer';
    } else if (isRateList) {
      title = 'Monthly Rate List';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        centerTitle: false,
      ),
      drawer: AppSidebar(
        currentDestination: _destination,
        onSelectDestination: (destination) {
          setState(() {
            _destination = destination;
            _activeToolId = null;
          });
        },
        onSelectTool: _handleSelectTool,
      ),
      body: isAbout
          ? const AboutPage()
          : isRateList
              ? const RateListHomePage()
              : HomePage(
                  onSelectTool: _handleSelectTool,
                  onOpenAbout: () {
                    setState(() {
                      _destination = AppDestination.about;
                      _activeToolId = null;
                    });
                  },
                ),
    );
  }
}
