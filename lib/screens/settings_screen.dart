import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/constants.dart';
import '../core/service_locator.dart';
import '../widgets/server_settings.dart';

/// Settings: theme, question-audio voice, microphone info, data, about.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  PermissionStatus? _micStatus;

  // ---------- Reminders diagnostics ----------
  String? _nextReminderText;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshMicStatus();
    _refreshNextReminder();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshMicStatus();
  }

  bool _micCheckFailed = false;

  Future<void> _refreshMicStatus() async {
    try {
      final status = await Services.speech.permissionStatus();
      if (mounted) {
          setState(() {
            _micCheckFailed = false;
            _micStatus = status;
          });
      }
    } catch (_) {
      if (mounted) setState(() => _micCheckFailed = true);
    }
  }

  String _micStatusText() {
    if (_micCheckFailed) return 'Could not check permission. Tap to retry.';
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
      // A permission request that throws must never leave the toggle dead
      // with no explanation.
      bool granted = false;
      try {
        granted = await Services.notifications.requestPermission();
      } catch (_) {
        granted = false;
      }
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Notifications are blocked — enable them in the app settings first.',
              ),
            ),
          );
        }
        return;
      }
    }
    await Services.settings.setReminderEnabled(enabled);
    // Scheduling can throw on some devices (e.g. broken timezone data, or
    // the OS silently dropping the alarm); surface the real reason.
    try {
      if (enabled) {
        await Services.notifications.scheduleDaily();
      } else {
        await Services.notifications.cancel();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError ? e.message : 'Could not update the reminder — it will be retried on the next app start.',
            ),
          ),
        );
      }
    }
    await _refreshNextReminder();
    if (mounted) setState(() {});
  }

  /// Shows what the OS actually has queued for the reminder. If the toggle
  /// is on but nothing is queued, the user sees it immediately instead of
  /// waiting a day for a notification that never comes.
  Future<void> _refreshNextReminder() async {
    if (!Services.settings.reminderEnabled) {
      if (mounted) setState(() => _nextReminderText = null);
      return;
    }
    try {
      final next = await Services.notifications.nextScheduledReminder();
      if (!mounted) return;
      setState(() {
        _nextReminderText = next == null
            ? 'Not scheduled — try turning the reminder off and on again.'
            : 'Next: ${_formatNextReminder(next)}';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _nextReminderText = 'Could not read the schedule.');
      }
    }
  }

  String _formatNextReminder(DateTime next) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(next.year, next.month, next.day);
    final diffDays = day.difference(today).inDays;
    final dayLabel = diffDays <= 0
        ? 'Today'
        : diffDays == 1
        ? 'Tomorrow'
        : '$diffDays days';
    final h = next.hour;
    final m = next.minute;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$dayLabel at $h12:${m.toString().padLeft(2, '0')} $period';
  }

  Future<void> _sendTestNotification() async {
    try {
      await Services.notifications.showTestNotification();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test sent — check your notification shade now.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send a test notification.')),
        );
      }
    }
  }

  Future<void> _pickReminderTime() async {
    final settings = Services.settings;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: settings.reminderHour,
        minute: settings.reminderMinute,
      ),
    );
    if (picked != null) {
      await settings.setReminderTime(picked.hour, picked.minute);
      try {
        await Services.notifications.scheduleDaily();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Time saved — the reminder itself will be scheduled on the next app start.',
              ),
            ),
          );
        }
      }
      await _refreshNextReminder();
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmClearProgress() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear progress?'),
        content: const Text(
          'This deletes practice history, unfinished drafts, your Rapid Fire best score, '
          'and saved questions. This cannot be undone.',
        ),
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
      await Services.saved.clear();
      await Services.settings.clearActivities();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Progress cleared — history, Rapid Fire best, and saved questions.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _editProfile() async {
    final settings = Services.settings;
    var name = settings.displayName;
    var band = settings.targetBand;
    var daily = settings.dailyGoal;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Study profile'),
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: name,
              maxLength: 32,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Display name',
                hintText: 'Optional',
              ),
              onChanged: (value) => name = value.trim(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<double>(
              initialValue: band ?? 0.0,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Target band'),
              items: [
                const DropdownMenuItem(value: 0.0, child: Text('No target')),
                for (var half = 2; half <= 18; half++)
                  DropdownMenuItem(
                    value: half / 2,
                    child: Text((half / 2).toStringAsFixed(1)),
                  ),
              ],
              onChanged: (value) => band = value == 0 ? null : value,
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<int>(
              initialValue: daily,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Daily goal'),
              items: [
                for (var i = 1; i <= 100; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(i == 1 ? '1 session' : '$i sessions'),
                  ),
              ],
              onChanged: (value) => daily = value ?? daily,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save != true) return;
    try {
      await settings.saveProfile(name, band, daily);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not save your study profile. Please retry.'),
            ),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final settings = Services.settings;
    final name = settings.displayName.trim();
    final goal = settings.dailyGoal;
    final target = settings.targetBand?.toStringAsFixed(1);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              children: [
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _editProfile,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 23,
                                backgroundColor: scheme.primaryContainer,
                                foregroundColor: scheme.onPrimaryContainer,
                                child: name.isEmpty
                                    ? const Icon(Icons.person_outline_rounded)
                                    : Text(name.characters.first.toUpperCase()),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name.isEmpty ? 'Study profile' : name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.titleMedium,
                                    ),
                                    Text(
                                      'Saved on this device',
                                      style: text.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit study profile',
                                onPressed: _editProfile,
                                icon: Icon(
                                  Icons.edit_outlined,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 28),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 16,
                            runSpacing: 12,
                            children: [
                              _Goal(
                                label: 'Target band',
                                value: target ?? 'Set a target',
                                color: scheme.primary,
                              ),
                              _Goal(
                                label: 'Daily goal',
                                value: goal == 1
                                    ? '1 session'
                                    : '$goal sessions',
                                color: scheme.tertiary,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const _SectionTitle('Preferences'),
                Card(
                  child: ValueListenableBuilder<ThemeMode>(
                    valueListenable: settings.themeMode,
                    builder: (context, mode, _) => SwitchListTile(
                      secondary: Icon(
                        Icons.dark_mode_outlined,
                        color: scheme.primary,
                      ),
                      title: const Text('Dark mode'),
                      value: mode == ThemeMode.dark,
                      onChanged: (dark) => settings.setThemeMode(
                        dark ? ThemeMode.dark : ThemeMode.light,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const ServerSettings(),
                const _SectionTitle('Voice and audio'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Question audio', style: text.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          'Adjust how questions are read aloud.',
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 18),
                        _SliderRow(
                          label: 'Speech rate',
                          value: settings.speechRate,
                          min: 0.2,
                          max: 1,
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
                          max: 2,
                          display: settings.speechPitch.toStringAsFixed(2),
                          onChanged: (v) =>
                              setState(() => settings.speechPitch = v),
                          onChangeEnd: (v) async {
                            await settings.setSpeechPitch(v);
                            await Services.audio.setPitch(v);
                          },
                        ),
                        const Divider(),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.mic_none_rounded,
                            color: scheme.primary,
                          ),
                          title: const Text('Microphone'),
                          subtitle: Text(_micStatusText()),
                          trailing: const Icon(
                            Icons.open_in_new_rounded,
                            size: 18,
                          ),
                          onTap: _micCheckFailed
                              ? _refreshMicStatus
                              : () async {
                                  if (!await openAppSettings() &&
                                      context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Open app permissions from Android Settings.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                        ),
                      ],
                    ),
                  ),
                ),
                const _SectionTitle('Practice reminders'),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: Icon(
                          Icons.notifications_outlined,
                          color: scheme.primary,
                        ),
                        title: const Text('Daily reminder'),
                        subtitle: const Text(
                          'A notification to practice speaking every day',
                        ),
                        value: settings.reminderEnabled,
                        onChanged: _toggleReminder,
                      ),
                      if (settings.reminderEnabled)
                        ListTile(
                          leading: Icon(
                            Icons.schedule_outlined,
                            color: scheme.primary,
                          ),
                          title: const Text('Reminder time'),
                          subtitle: Text(_reminderTimeText()),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _pickReminderTime,
                        ),
                      if (settings.reminderEnabled)
                        ListTile(
                          leading: Icon(
                            Icons.event_outlined,
                            color: scheme.primary,
                          ),
                          title: const Text('Next reminder'),
                          subtitle: Text(_nextReminderText ?? 'Checking…'),
                        ),
                      ListTile(
                        leading: Icon(
                          Icons.notifications_active_outlined,
                          color: scheme.primary,
                        ),
                        title: const Text('Send test notification'),
                        subtitle: const Text(
                          'Checks that notifications can appear on this phone',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _sendTestNotification,
                      ),
                    ],
                  ),
                ),

                const _SectionTitle('Data and privacy'),
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: scheme.error,
                    ),
                    title: const Text('Clear progress'),
                    subtitle: const Text(
                      'Remove practice history and saved questions',
                    ),
                    onTap: _confirmClearProgress,
                  ),
                ),
                const _SectionTitle('About'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${AppConstants.appName} · ${AppConstants.appVersion}',
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Practice all four IELTS skills at your own pace. AI feedback and band estimates are unofficial.',
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Goal extends StatelessWidget {
  const _Goal({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
      ),
    ],
  );
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10, left: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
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
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodyLarge),
            Text(
              display,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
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
