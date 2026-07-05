import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import 'bills_screen.dart';
import 'dashboard_screen.dart';
import 'more_screen.dart';
import 'reports_screen.dart';
import 'rooms_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        // Rebuild the visible tab fresh each time (keeps data current and
        // ensures theme changes apply immediately across the app).
        final pages = [
          DashboardScreen(key: UniqueKey()),
          RoomsScreen(key: UniqueKey()),
          BillsScreen(key: UniqueKey()),
          ReportsScreen(key: UniqueKey()),
          MoreScreen(key: UniqueKey()),
        ];

        return Scaffold(
          body: pages[_index],
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _index,
            onTap: (i) => setState(() => _index = i),
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.meeting_room_outlined), label: 'Rooms'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.receipt_long_outlined), label: 'Bills'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart_outlined), label: 'Reports'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.more_horiz), label: 'More'),
            ],
          ),
        );
      },
    );
  }
}
