import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/constants.dart';
import '../core/service_locator.dart';

/// Settings: theme, question-audio voice, microphone info, data, about.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  PermissionStatus? _micStatus;

  @override
  void initState() {
    super.initState();
    _refreshMicStatus();
  }

  Future<void> _refreshMicStatus() async {
    final status = await Services.speech.permissionStatus();
    if (mounted) setState(() => _micStatus = status);
  }

  String _micStatusText() {
    switch (_micStatus) {
      case PermissionStatus.granted:
        return 'Granted — ready to record';
      case PermissionStatus.denied:
        return 'Not granted yet — you will be asked when you record';
      case PermissionStatus.permanentlyDenied:
      case PermissionStatus.restricted:
        return 'Blocked — enable it in the app settings';
      default:
        return 'Checking…';
    }
  }

  String _reminderTimeText() {
    final h = Services.settings.reminderHour;
    final m = Services.settings.reminderMinute;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  Future<void> _toggleReminder(bool enabled) async {
    if (enabled) {
      final granted = await Services.notifications.requestPermission();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Notifications are blocked — enable them in the app settings first.'),
            ),
          );
        }
        return;
      }
    }
    await Services.settings.setReminderEnabled(enabled);
    if (enabled) {
      await Services.notifications.scheduleDaily();
    } else {
      await Services.notifications.cancel();
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickReminderTime() async {
    final settings = Services.settings;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: settings.reminderHour, minute: settings.reminderMinute),
    );
    if (picked != null) {
      await settings.setReminderTime(picked.hour, picked.minute);
      await Services.notifications.scheduleDaily();
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmClearProgress() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear progress?'),
        content: const Text(
            'This deletes all saved practice history. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await Services.progress.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Progress cleared.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final settings = Services.settings;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          _SectionTitle('Appearance'),
          Card(
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: settings.themeMode,
              builder: (context, mode, _) {
                return RadioGroup<ThemeMode>(
                  groupValue: mode,
                  onChanged: (value) =>
                      settings.setThemeMode(value!),
                  child: const Column(
                    children: [
                      RadioListTile<ThemeMode>(
                        title: Text('White'),
                        subtitle: Text('Default bright theme'),
                        secondary:
                            Icon(Icons.light_mode_outlined),
                        value: ThemeMode.light,
                      ),
                      RadioListTile<ThemeMode>(
                        title: Text('Dark'),
                        subtitle: Text('Dark theme'),
                        secondary:
                            Icon(Icons.dark_mode_outlined),
                        value: ThemeMode.dark,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle('Question audio'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  _SliderRow(
                    label: 'Speech rate',
                    value: settings.speechRate,
                    min: 0.2,
                    max: 1.0,
                    display: '${(settings.speechRate * 100).round()}%',
                    onChanged: (v) =>
                        setState(() => settings.speechRate = v),
                    onChangeEnd: (v) async {
                      await settings.setSpeechRate(v);
                      await Services.audio.setRate(v);
                    },
                  ),
                  _SliderRow(
                    label: 'Pitch',
                    value: settings.speechPitch,
                    min: 0.5,
                    max: 2.0,
                    display: settings.speechPitch.toStringAsFixed(2),
                    onChanged: (v) =>
                        setState(() => settings.speechPitch = v),
                    onChangeEnd: (v) async {
                      await settings.setSpeechPitch(v);
                      await Services.audio.setPitch(v);
                    },
                  ),
                  Text(
                    'Used when questions are read aloud. Changes apply immediately.',
                    style: text.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle('Practice reminders'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary:
                      Icon(Icons.notifications_outlined, color: scheme.primary),
                  title: const Text('Daily reminder'),
                  subtitle: const Text(
                      'A notification to practice speaking every day'),
                  value: settings.reminderEnabled,
                  onChanged: _toggleReminder,
                ),
                if (settings.reminderEnabled)
                  ListTile(
                    leading: Icon(Icons.schedule_outlined,
                        color: scheme.primary),
                    title: const Text('Reminder time'),
                    subtitle: Text(_reminderTimeText()),
                    trailing:
                        const Icon(Icons.chevron_right_rounded),
                    onTap: _pickReminderTime,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle('Microphone'),
          Card(
            child: ListTile(
              leading: Icon(Icons.mic_outlined, color: scheme.primary),
              title: const Text('Microphone permission'),
              subtitle: Text(_micStatusText()),
              trailing: TextButton(
                onPressed: () async {
                  await openAppSettings();
                  await _refreshMicStatus();
                },
                child: const Text('App settings'),
              ),
              onTap: _refreshMicStatus,
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle('Data'),
          Card(
            child: ListTile(
              leading: Icon(Icons.delete_outline_rounded,
                  color: scheme.error),
              title: const Text('Clear progress'),
              subtitle:
                  const Text('Delete all saved practice history'),
              onTap: _confirmClearProgress,
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle('About'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppConstants.appName,
                    style: text.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'Version ${AppConstants.appVersion}',
                    style: text.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Practice. Speak. Improve. IELTSPro helps you build English speaking confidence with IELTS-style questions and timed speaking challenges.',
                    style: text.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Scores are estimated practice scores for learning — not official IELTS scores.',
                    style: text.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    required this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodyLarge),
            Text(display,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600)),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: 16,
          label: display,
          onChanged: onChanged,
          onChangeEnd: onChangeEnd,
        ),
      ],
    );
  }
}
