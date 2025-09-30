import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import '../models/journal_entry.dart';
import '../notifications_helper.dart';
import 'historypage.dart';
import 'dashboard.dart';
import 'timeinterval.dart';
import 'settings.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  late final TextEditingController _controller;
  late final TextEditingController _titleController;
  late final FocusNode _focusNode;
  late final FocusNode _titleFocusNode;
  late final AnimationController _buttonAnimationController;
  late final Animation<double> _buttonScaleAnimation;
  late Box<JournalEntry> journalBox;
  late Box settingsBox;
  
  int _wordCount = 0;
  bool _isSubmitting = false;
  int _timeInterval = 60; // Default 60 minutes

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _titleController = TextEditingController();
    _focusNode = FocusNode();
    _titleFocusNode = FocusNode();
    journalBox = Hive.box<JournalEntry>('journal_entries');
    settingsBox = Hive.box('settings');
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
    
    _buttonAnimationController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    
    _buttonScaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(
      parent: _buttonAnimationController,
      curve: Curves.easeInOut,
    ));
    
    _controller.addListener(_updateWordCount);
    _loadSettings();
  }

  @override
  void dispose() {
    _controller.removeListener(_updateWordCount);
    _controller.dispose();
    _titleController.dispose();
    _focusNode.dispose();
    _titleFocusNode.dispose();
    _buttonAnimationController.dispose();
    super.dispose();
  }

  void _loadSettings() {
    setState(() {
      _timeInterval = settingsBox.get('time_interval', defaultValue: 60);
    });
    _scheduleNotifications();
  }

  void _scheduleNotifications() async {
    final notificationsEnabled = settingsBox.get('notifications', defaultValue: false);

    if (notificationsEnabled) {
      NotificationsHelper.scheduleCustomInterval(_timeInterval);
    } else {
      await NotificationsHelper.cancelAllNotifications();
      print('Notifications disabled - all notifications cancelled');
    }
  }

  void _updateWordCount() {
    final words = _controller.text.trim().split(RegExp(r'\s+'));
    setState(() {
      _wordCount = _controller.text.trim().isEmpty ? 0 : words.length;
    });
  }

  void _submitEntry() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      _showErrorDialog("Please write something before submitting!");
      return;
    }

    setState(() => _isSubmitting = true);
    
    await _buttonAnimationController.forward();
    await _buttonAnimationController.reverse();

    final newEntry = JournalEntry()
      ..content = text
      ..timestamp = DateTime.now()
      ..title = _titleController.text.trim().isEmpty ? null : _titleController.text.trim();

    await journalBox.add(newEntry);
    _controller.clear();
    _titleController.clear();
    
    setState(() => _isSubmitting = false);
    
    _showSuccessDialog();
    
    HapticFeedback.lightImpact();
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_circle_outline,
                    color: Colors.green[400],
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Entry Saved',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800],
                    fontFamily: 'SF Pro Display',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your reflection has been successfully saved to your journal.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontFamily: 'SF Pro Text',
                  ),
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.purple[50],
                    foregroundColor: Colors.purple[600],
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontFamily: 'SF Pro Text',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red[400]),
            const SizedBox(width: 8),
            const Text(
              'Oops!',
              style: TextStyle(fontFamily: 'SF Pro Display'),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'SF Pro Text'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'Got it',
              style: TextStyle(fontFamily: 'SF Pro Text'),
            ),
          ),
        ],
      ),
    );
  }

  int get totalEntries => journalBox.length;

  int get todayEntries {
    final now = DateTime.now();
    return journalBox.values.where((entry) {
      return entry.timestamp.year == now.year &&
             entry.timestamp.month == now.month &&
             entry.timestamp.day == now.day;
    }).length;
  }

  Widget _buildStatsRow() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem("Total Entries", totalEntries.toString(), Icons.book_outlined),
          Container(width: 1, height: 30, color: Colors.grey[300]),
          _buildStatItem("Today", todayEntries.toString(), Icons.today_outlined),
          Container(width: 1, height: 30, color: Colors.grey[300]),
          GestureDetector(
            onTap: () {
              showTimeIntervalDialog(context, onIntervalChanged: () {
                setState(() {
                  _loadSettings();
                });
              });
            },
            child: _buildStatItem("Interval", "${_timeInterval}min", Icons.schedule),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.purple[400], size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.purple[600],
            fontFamily: 'SF Pro Display',
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey[600],
            fontFamily: 'SF Pro Text',
          ),
        ),
      ],
    );
  }

  String _getTimeBasedPrompt() {
    if (_timeInterval <= 60) {
      return "What did you do in the previous $_timeInterval minutes?";
    } else {
      final hours = (_timeInterval / 60).floor();
      final minutes = _timeInterval % 60;
      if (minutes == 0) {
        return "What did you do in the previous ${hours == 1 ? 'hour' : '$hours hours'}?";
      } else {
        return "What did you do in the previous ${hours}h ${minutes}m?";
      }
    }
  }

  void showTimeIntervalDialog(BuildContext context, {required VoidCallback onIntervalChanged}) {
    final TextEditingController intervalController = TextEditingController(text: _timeInterval.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.timer, color: Colors.purple[400]),
            const SizedBox(width: 8),
            const Text('Set Interval'),
          ],
        ),
        content: TextField(
          controller: intervalController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Interval (minutes)',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple[400],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              final int? newInterval = int.tryParse(intervalController.text);
              if (newInterval != null && newInterval > 0) {
                await settingsBox.put('time_interval', newInterval);
                setState(() {
                  _timeInterval = newInterval;
                });
                _scheduleNotifications();
                onIntervalChanged();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Interval updated to $newInterval minutes'),
                      backgroundColor: Colors.green[400],
                    ),
                  );
                }
              } else {
                if (mounted) {
                  _showErrorDialog('Please enter a valid interval in minutes');
                }
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.purple[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.black87,
        title: const Text(
          "MindPing",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            fontFamily: 'SF Pro Display',
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStatsRow(),
            Container(
              padding: const EdgeInsets.all(20),
              margin: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                _getTimeBasedPrompt(),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[800],
                  fontFamily: 'SF Pro Display',
                ),
                textAlign: TextAlign.center,
              ),
            ),
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: TextField(
                controller: _titleController,
                focusNode: _titleFocusNode,
                textInputAction: TextInputAction.next,
                onSubmitted: (_) => _focusNode.requestFocus(),
                decoration: InputDecoration(
                  hintText: "Add a title (optional)",
                  hintStyle: TextStyle(
                    color: Colors.grey[400],
                    fontFamily: 'SF Pro Text',
                  ),
                  filled: true,
                  fillColor: Colors.transparent,
                  contentPadding: const EdgeInsets.all(20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.grey[200]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.purple[300]!, width: 2),
                  ),
                ),
                style: const TextStyle(
                  fontFamily: 'SF Pro Text',
                  fontSize: 16,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                maxLines: 8,
                minLines: 6,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: "Start writing your reflection...",
                  hintStyle: TextStyle(
                    color: Colors.grey[400],
                    fontFamily: 'SF Pro Text',
                  ),
                  filled: true,
                  fillColor: Colors.transparent,
                  contentPadding: const EdgeInsets.all(20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.grey[200]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.purple[300]!, width: 2),
                  ),
                ),
                style: const TextStyle(
                  fontFamily: 'SF Pro Text',
                  fontSize: 16,
                  height: 1.5,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "$_wordCount words",
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                      fontFamily: 'SF Pro Text',
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _buttonScaleAnimation,
                    builder: (context, child) => Transform.scale(
                      scale: _buttonScaleAnimation.value,
                      child: ElevatedButton.icon(
                        onPressed: _isSubmitting ? null : _submitEntry,
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Icon(Icons.send, size: 18),
                        label: Text(
                          _isSubmitting ? "Saving..." : "Submit Entry",
                          style: const TextStyle(fontFamily: 'SF Pro Text'),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purple[400],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                          elevation: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}