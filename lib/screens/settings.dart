import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mindping/notifications_helper.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with TickerProviderStateMixin {
  Widget _buildStatusRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const Spacer(),
          Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
  bool notificationsEnabled = false;
  String userName = '';
  String selectedGender = 'male';
  String selectedTheme = 'light';
  bool soundEnabled = true;
  String selectedLanguage = 'English';

  late Box settingsBox;
  late AnimationController _profileAnimationController;
  late Animation<double> _profileAnimation;

  final List<String> genderOptions = ['male', 'female', 'other'];
  final List<String> themeOptions = ['light', 'dark', 'system'];
  final List<String> languageOptions = ['English', 'Spanish', 'French', 'German', 'Hindi', 'Tamil'];

  @override
  void initState() {
    super.initState();
    _initializeSettings();
    _initializeAnimations();
  }

  void _initializeSettings() async {
    try {
      settingsBox = Hive.box('settings');
      setState(() {
        notificationsEnabled = settingsBox.get('notifications', defaultValue: false);
        userName = settingsBox.get('username', defaultValue: 'MindPing User');
        selectedGender = settingsBox.get('gender', defaultValue: 'male');
        selectedTheme = settingsBox.get('theme', defaultValue: 'light');
        soundEnabled = settingsBox.get('sound', defaultValue: true);
        selectedLanguage = settingsBox.get('language', defaultValue: 'English');
      });
    } catch (e) {
      _showErrorDialog('Error loading settings: $e');
    }
  }

  void _initializeAnimations() {
    _profileAnimationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _profileAnimation = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(
      parent: _profileAnimationController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _profileAnimationController.dispose();
    super.dispose();
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    try {
      await settingsBox.put(key, value);
    } catch (e) {
      _showErrorDialog('Error saving settings: $e');
    }
  }

  Future<void> _showNotificationStatus() async {
    try {
      final status = await NotificationsHelper.getNotificationStatus();

      if (!mounted) return;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.info, color: Colors.blue[400]),
              const SizedBox(width: 8),
              const Text('Notification Status'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatusRow(
                'App Notifications',
                status['appEnabled'] ? 'Enabled' : 'Disabled',
                status['appEnabled'] ? Colors.green : Colors.red,
              ),
              _buildStatusRow(
                'Device Permissions',
                status['deviceEnabled'] ? 'Granted' : 'Denied',
                status['deviceEnabled'] ? Colors.green : Colors.red,
              ),
              _buildStatusRow('Pending Reminders', '${status['pendingCount']}', Colors.blue),
              _buildStatusRow('Reminder Interval', '${status['currentInterval']} min', Colors.purple),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Close', style: TextStyle(color: Colors.purple[400])),
            ),
            if (!status['deviceEnabled'])
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[400],
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  NotificationsHelper.requestPermissions().then((granted) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(granted
                              ? 'Notifications enabled'
                              : 'Please enable notifications in device settings'),
                          backgroundColor: granted ? Colors.green[400] : Colors.orange[400],
                        ),
                      );
                    }
                  });
                },
                child: const Text('Settings'),
              ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        _showErrorDialog('Failed to get notification status: $e');
      }
    }
  }

  void _showErrorDialog(String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Error", style: TextStyle(color: Colors.red[600])),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("OK", style: TextStyle(color: Colors.purple[400])),
          ),
        ],
      ),
    );
  }

  void toggleNotifications(bool value) async {
    setState(() {
      notificationsEnabled = value;
    });
    await _saveSetting('notifications', value);

    try {
      if (value) {
        await _scheduleNotificationReminder();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Interval reminders enabled'),
              backgroundColor: Colors.green[400],
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else {
        await NotificationsHelper.cancelAllNotifications();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Interval reminders disabled'),
              backgroundColor: Colors.orange[400],
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          notificationsEnabled = !value;
        });
        await _saveSetting('notifications', !value);
        _showErrorDialog('Failed to ${value ? 'enable' : 'disable'} notifications: $e');
      }
    }
  }

  Future<void> _scheduleNotificationReminder() async {
    try {
      if (!mounted) {
        throw Exception('Widget not mounted');
      }

      final settingsBox = Hive.box('settings');
      final interval = settingsBox.get('time_interval', defaultValue: 60);

      await NotificationsHelper.updateReminderInterval(interval);

    } catch (e) {
      print('Error in _scheduleNotificationReminder: $e');
      if (mounted) {
        _showErrorDialog('Failed to schedule notification: $e');
      }
      rethrow;
    }
  }

  void editNameDialog() {
    final controller = TextEditingController(text: userName);
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.edit, color: Colors.purple[400]),
            const SizedBox(width: 8),
            const Text("Edit Profile", style: TextStyle(color: Colors.black87)),
          ],
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            decoration: InputDecoration(
              labelText: "Name",
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.purple[400]!),
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Name cannot be empty';
              }
              if (value.trim().length < 2) {
                return 'Name must be at least 2 characters';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Cancel", style: TextStyle(color: Colors.grey[600])),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple[400],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                setState(() {
                  userName = controller.text.trim();
                });
                _saveSetting('username', userName);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Profile updated successfully!'),
                    backgroundColor: Colors.green[400],
                  ),
                );
              }
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _selectGender() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Select Gender',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 20),
            ...genderOptions.map((gender) => ListTile(
              leading: Icon(
                gender == 'male' ? Icons.male : gender == 'female' ? Icons.female : Icons.person,
                color: Colors.purple[400],
              ),
              title: Text(gender.toUpperCase()),
              trailing: selectedGender == gender ? Icon(Icons.check, color: Colors.green[400]) : null,
              onTap: () {
                setState(() {
                  selectedGender = gender;
                });
                _saveSetting('gender', gender);
                Navigator.pop(ctx);
              },
            )),
          ],
        ),
      ),
    );
  }

  void clearEntries() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning, color: Colors.orange[400]),
            const SizedBox(width: 8),
            const Text("Clear All Entries?"),
          ],
        ),
        content: const Text(
          "This will permanently remove all saved journal entries. This action cannot be undone.",
          style: TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Cancel", style: TextStyle(color: Colors.grey[600])),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              try {
                final entriesBox = Hive.box('journal_entries');
                await entriesBox.clear();
                Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('All entries cleared successfully'),
                      backgroundColor: Colors.orange[400],
                    ),
                  );
                }
              } catch (e) {
                Navigator.pop(ctx);
                if (mounted) {
                  _showErrorDialog('Error clearing entries: $e');
                }
              }
            },
            child: const Text("Clear All"),
          ),
        ],
      ),
    );
  }

  void resetApp() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.restart_alt, color: Colors.red),
            const SizedBox(width: 8),
            const Text("Reset App?"),
          ],
        ),
        content: const Text(
          "This will permanently delete all app data including settings, entries, and preferences. This action cannot be undone.",
          style: TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Cancel", style: TextStyle(color: Colors.grey[600])),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              try {
                await Hive.deleteFromDisk();
                Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('App reset successfully'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                Navigator.pop(ctx);
                if (mounted) {
                  _showErrorDialog('Error resetting app: $e');
                }
              }
            },
            child: const Text("Reset App"),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingCard({
    required String title,
    String? subtitle,
    required Widget trailing,
    VoidCallback? onTap,
    IconData? leading,
    Color? iconColor,
  }) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      child: ListTile(
        leading: leading != null
            ? Icon(leading, color: iconColor ?? Colors.purple[400])
            : null,
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle,
                style: TextStyle(color: Colors.grey[600]),
              )
            : null,
        trailing: trailing,
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String avatarPath = selectedGender == 'male'
        ? 'assets/male.png'
        : selectedGender == 'female'
            ? 'assets/female.png'
            : 'assets/default.png';

    return Scaffold(
      backgroundColor: Colors.purple[50],
      appBar: AppBar(
        title: const Text("Settings", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: Colors.purple[400],
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            ScaleTransition(
              scale: _profileAnimation,
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                color: Colors.white,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: [Colors.purple[400]!, Colors.purple[600]!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: Colors.white,
                            child: CircleAvatar(
                              radius: 35,
                              backgroundImage: AssetImage(avatarPath),
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                userName,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                selectedGender.toUpperCase(),
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.9),
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                onPressed: () {
                                  _profileAnimationController.forward().then((_) {
                                    _profileAnimationController.reverse();
                                  });
                                  editNameDialog();
                                },
                                icon: const Icon(Icons.edit, size: 16),
                                label: const Text("Edit Profile"),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.purple[400],
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Preferences',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildSettingCard(
              title: 'Reminders',
              subtitle: 'Enable notification reminders',
              leading: Icons.notifications,
              iconColor: Colors.blue[400],
              trailing: Switch(
                value: notificationsEnabled,
                onChanged: toggleNotifications,
                activeColor: Colors.purple[400],
              ),
            ),
            _buildSettingCard(
              title: 'Gender',
              subtitle: selectedGender.toUpperCase(),
              leading: selectedGender == 'male'
                  ? Icons.male
                  : selectedGender == 'female'
                      ? Icons.female
                      : Icons.person,
              iconColor: Colors.green[400],
              trailing: Icon(Icons.chevron_right, color: Colors.grey[400]),
              onTap: _selectGender,
            ),
            _buildSettingCard(
              title: 'Sound Effects',
              subtitle: 'App sounds and feedback',
              leading: Icons.volume_up,
              iconColor: Colors.purple[400],
              trailing: Switch(
                value: soundEnabled,
                onChanged: (value) {
                  setState(() {
                    soundEnabled = value;
                  });
                  _saveSetting('sound', value);
                  if (notificationsEnabled) {
                    _scheduleNotificationReminder().catchError((e) {
                      if (mounted) {
                        _showErrorDialog('Failed to update sound settings: $e');
                      }
                    });
                  }
                },
                activeColor: Colors.purple[400],
              ),
            ),
            _buildSettingCard(
              title: 'Notification Status',
              subtitle: 'Check notification permissions & status',
              leading: Icons.notifications_active,
              iconColor: Colors.orange[400],
              trailing: Icon(Icons.chevron_right, color: Colors.grey[400]),
              onTap: _showNotificationStatus,
            ),
            const SizedBox(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Data Management',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildSettingCard(
              title: 'Clear All Entries',
              subtitle: 'Remove all saved journal data',
              leading: Icons.delete_forever,
              iconColor: Colors.red,
              trailing: Icon(Icons.chevron_right, color: Colors.grey[400]),
              onTap: clearEntries,
            ),
            const SizedBox(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'About',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildSettingCard(
              title: 'About MindPing',
              subtitle: 'Version 1.0.0\nCreated by Dhinakaran',
              leading: Icons.info_outline,
              iconColor: Colors.blue[400],
              trailing: Icon(Icons.chevron_right, color: Colors.grey[400]),
            ),
            _buildSettingCard(
              title: 'Reset App',
              subtitle: 'Caution: Clears all app data',
              leading: Icons.restart_alt,
              iconColor: Colors.red,
              trailing: Icon(Icons.chevron_right, color: Colors.grey[400]),
              onTap: resetApp,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}