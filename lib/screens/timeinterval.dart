import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

// Function to show time interval selection dialog
void showTimeIntervalDialog(BuildContext context, {VoidCallback? onIntervalChanged}) {
  // List of available time intervals (in minutes)
  final List<Map<String, dynamic>> intervals = [
    {'label': '5 minutes', 'value': 5},
    {'label': '10 minutes', 'value': 10},
    {'label': '15 minutes', 'value': 15},
    {'label': '30 minutes', 'value': 30},
    {'label': '45 minutes', 'value': 45},
    {'label': '1 hour', 'value': 60},
    {'label': '1.5 hours', 'value': 90},
    {'label': '2 hours', 'value': 120},
    {'label': '3 hours', 'value': 180},
    {'label': '4 hours', 'value': 240},
    {'label': '6 hours', 'value': 360},
    {'label': '8 hours', 'value': 480},
  ];

  // Get current interval from Hive
  final settingsBox = Hive.box('settings');
  final currentInterval = settingsBox.get('time_interval', defaultValue: 60);

  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext context) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: BoxConstraints(maxHeight: 500),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.purple[50],
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule,
                      color: Colors.purple[400],
                      size: 24,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Select Reminder Interval',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.purple[600],
                          fontFamily: 'SF Pro Display',
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close, color: Colors.grey[600]),
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints(),
                    ),
                  ],
                ),
              ),
              
              // Subtitle
              Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Text(
                  'Choose how often you want to be reminded to reflect',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontFamily: 'SF Pro Text',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              
              // Intervals List
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: intervals.length,
                  itemBuilder: (context, index) {
                    final interval = intervals[index];
                    final isSelected = interval['value'] == currentInterval;
                    
                    return Container(
                      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.purple[50] : null,
                        borderRadius: BorderRadius.circular(12),
                        border: isSelected 
                            ? Border.all(color: Colors.purple[300]!, width: 1.5)
                            : null,
                      ),
                      child: ListTile(
                        title: Text(
                          interval['label'],
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                            color: isSelected ? Colors.purple[700] : Colors.grey[800],
                            fontFamily: 'SF Pro Text',
                          ),
                        ),
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.purple[100] : Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.access_time,
                            color: isSelected ? Colors.purple[600] : Colors.grey[500],
                            size: 20,
                          ),
                        ),
                        trailing: isSelected 
                            ? Icon(
                                Icons.check_circle,
                                color: Colors.purple[600],
                                size: 20,
                              )
                            : null,
                        onTap: () {
                          Navigator.of(context).pop();
                          _handleIntervalSelection(context, interval['value'], interval['label'], onIntervalChanged);
                        },
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      ),
                    );
                  },
                ),
              ),
              
              SizedBox(height: 16),
            ],
          ),
        ),
      );
    },
  );
}

// Handle the selected time interval
void _handleIntervalSelection(BuildContext context, int minutes, String label, VoidCallback? onIntervalChanged) {
  try {
    // Save to Hive settings box (matching your existing pattern)
    final settingsBox = Hive.box('settings');
    settingsBox.put('time_interval', minutes);
    
    // Show success feedback
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Reminder interval set to $label',
                style: TextStyle(fontFamily: 'SF Pro Text'),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green[400],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: Duration(seconds: 3),
      ),
    );
    
    // Trigger a rebuild of the HomePage to update the UI and restart timer
    // Use the callback if provided, otherwise try to find HomePage directly
    if (onIntervalChanged != null) {
      onIntervalChanged();
    } else {
      _notifyHomePageOfChange(context);
    }
    
  } catch (e) {
    // Show error feedback
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.white, size: 20),
            SizedBox(width: 12),
            Text(
              'Failed to save interval setting',
              style: TextStyle(fontFamily: 'SF Pro Text'),
            ),
          ],
        ),
        backgroundColor: Colors.red[400],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: Duration(seconds: 3),
      ),
    );
  }
}

// Notify HomePage to reload settings and restart timer
void _notifyHomePageOfChange(BuildContext context) {
  // Find the HomePage state in the widget tree and trigger a rebuild
  try {
    // Navigate up the widget tree to find the HomePage state
    final homePageState = context.findAncestorStateOfType<State>();
    
    if (homePageState != null && homePageState.mounted) {
      // Cast to dynamic to access setState method
      final dynamicState = homePageState as dynamic;
      
      // Check if this is actually the HomePage state by checking for our specific methods
      if (dynamicState.widget.runtimeType.toString() == 'HomePage') {
        dynamicState.setState(() {
          // Call the specific methods from HomePage to reload settings and restart timer
          dynamicState._loadSettings();
          dynamicState._startReminderTimer();
        });
        
        print('Successfully updated HomePage with new interval');
      }
    }
  } catch (e) {
    print('Could not directly update HomePage, will update on next rebuild: $e');
    // The HomePage will still pick up the change on next build cycle
  }
}

// Helper function to format interval for display (matching your existing pattern)
String formatIntervalDisplay(int minutes) {
  if (minutes < 60) {
    return "${minutes}min";
  } else {
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    
    if (remainingMinutes == 0) {
      return "${hours}h";
    } else {
      return "${hours}h${remainingMinutes}m";
    }
  }
}

// Helper function to get readable interval description
String getIntervalDescription(int minutes) {
  if (minutes < 60) {
    return "$minutes minutes";
  } else {
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    
    if (remainingMinutes == 0) {
      return hours == 1 ? "1 hour" : "$hours hours";
    } else {
      return "${hours}h ${remainingMinutes}m";
    }
  }
}