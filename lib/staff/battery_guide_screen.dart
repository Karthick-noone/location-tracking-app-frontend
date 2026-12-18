import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/theme.dart';
import '../widgets/glass_card.dart';

class BatteryGuideScreen extends StatelessWidget {
  const BatteryGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const steps = [
      ('Turn off battery optimization', 'Set this app to "Unrestricted" / "No restrictions" in battery settings.'),
      ('Allow auto-start', 'Xiaomi, Oppo, Vivo, Realme: Settings > Apps > this app > Autostart ON.'),
      ('Lock the app in recents', 'Open recent apps, long-press the app card and choose Lock.'),
      ('Samsung: never sleeping apps', 'Settings > Battery > Background usage limits > remove this app from sleeping apps.'),
      ('Location: Allow all the time', 'App settings > Permissions > Location > Allow all the time.'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Keep tracking alive')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Some phones stop background apps to save battery. This is the most '
            'common reason tracking stops. Do these once:',
            style: TextStyle(color: Colors.white.withOpacity(0.7)),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.accent.withOpacity(0.2),
                      child: Text('${i + 1}',
                          style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(steps[i].$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(steps[i].$2,
                              style: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => Permission.ignoreBatteryOptimizations.request(),
            icon: const Icon(Icons.battery_charging_full_rounded),
            label: const Text('Disable battery optimization'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: openAppSettings,
            icon: const Icon(Icons.settings_rounded),
            label: const Text('Open app settings'),
          ),
        ],
      ),
    );
  }
}
