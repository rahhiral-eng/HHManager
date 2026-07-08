import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// App-level preferences: theme (dark/light) and font size. Distinct from
/// Business Settings (which holds branding, QR, PAN, etc.).
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  final s = AppSettings.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('App Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Theme',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                          value: 'light',
                          label: Text('Light'),
                          icon: Icon(Icons.light_mode)),
                      ButtonSegment(
                          value: 'dark',
                          label: Text('Dark'),
                          icon: Icon(Icons.dark_mode)),
                      ButtonSegment(
                          value: 'system',
                          label: Text('System'),
                          icon: Icon(Icons.brightness_auto)),
                    ],
                    selected: {s.themeMode},
                    onSelectionChanged: (sel) {
                      s.setThemeMode(sel.first);
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'System follows your phone\'s light/dark setting.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Font Size',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(
                        _label(s.fontScale),
                        style: const TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Preview: the quick brown fox.',
                    style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14 * s.fontScale),
                  ),
                  Slider(
                    value: s.fontScale,
                    min: 0.85,
                    max: 1.3,
                    divisions: 9,
                    activeColor: AppColors.gold,
                    label: _label(s.fontScale),
                    onChanged: (v) {
                      s.setFontScale(double.parse(v.toStringAsFixed(2)));
                      setState(() {});
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () {
                          s.setFontScale(1.0);
                          setState(() {});
                        },
                        child: const Text('Reset To Default'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _label(double scale) {
    if (scale <= 0.9) return 'Small';
    if (scale <= 1.05) return 'Normal';
    if (scale <= 1.2) return 'Large';
    return 'Extra Large';
  }
}
