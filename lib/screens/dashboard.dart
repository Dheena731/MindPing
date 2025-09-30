import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart';
import '../models/journal_entry.dart';
import 'dart:math';

class DashboardPage extends StatefulWidget {
  @override
  _DashboardPageState createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> with TickerProviderStateMixin {
  List<JournalEntry> _entries = [];
  late AnimationController _animationController;
  late AnimationController _cardAnimationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  
  Map<String, int> _wordFrequency = {};
  List<MapEntry<String, int>> _topWords = [];
  int _totalEntries = 0;
  int _totalWords = 0;
  int _currentStreak = 0;
  int _longestStreak = 0;
  double _averageWordsPerEntry = 0;
  Map<String, int> _entriesPerMonth = {};
  List<String> _commonStopWords = [
    'the', 'a', 'an', 'and', 'or', 'but', 'in', 'on', 'at', 'to', 'for', 'of', 'with', 'by',
    'is', 'are', 'was', 'were', 'be', 'been', 'being', 'have', 'has', 'had', 'do', 'does', 'did',
    'will', 'would', 'could', 'should', 'may', 'might', 'must', 'can', 'shall', 'i', 'you', 'he',
    'she', 'it', 'we', 'they', 'me', 'him', 'her', 'us', 'them', 'my', 'your', 'his', 'their',
    'this', 'that', 'these', 'those', 'am', 'not', 'so', 'if', 'about', 'up', 'out', 'what',
    'when', 'where', 'who', 'why', 'how', 'all', 'any', 'both', 'each', 'few', 'more', 'most',
    'other', 'some', 'such', 'no', 'nor', 'only', 'own', 'same', 'than', 'too', 'very', 'just'
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );
    _cardAnimationController = AnimationController(
      duration: Duration(milliseconds: 1200),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(begin: Offset(0, 0.3), end: Offset.zero).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );
    
    _loadAndAnalyzeEntries();
    _animationController.forward();
    _cardAnimationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _cardAnimationController.dispose();
    super.dispose();
  }

  void _loadAndAnalyzeEntries() {
    final box = Hive.box<JournalEntry>('journal_entries');
    setState(() {
      _entries = box.values.toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    });
    _analyzeEntries();
  }

  void _analyzeEntries() {
    if (_entries.isEmpty) return;

    _totalEntries = _entries.length;
    _wordFrequency.clear();
    _entriesPerMonth.clear();
    
    int totalWords = 0;
    
    // Analyze each entry
    for (var entry in _entries) {
      // Word count and frequency analysis
      List<String> words = entry.content.toLowerCase()
          .replaceAll(RegExp(r'[^\w\s]'), '')
          .split(RegExp(r'\s+'))
          .where((word) => word.isNotEmpty && !_commonStopWords.contains(word) && word.length > 2)
          .toList();
      
      totalWords += words.length;
      
      for (String word in words) {
        _wordFrequency[word] = (_wordFrequency[word] ?? 0) + 1;
      }
      
      // Monthly entries count
      String monthKey = DateFormat('MMM yyyy').format(entry.timestamp);
      _entriesPerMonth[monthKey] = (_entriesPerMonth[monthKey] ?? 0) + 1;
    }
    
    _totalWords = totalWords;
    _averageWordsPerEntry = _totalEntries > 0 ? totalWords / _totalEntries : 0;
    
    // Get top words (excluding common stop words)
    _topWords = _wordFrequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _topWords = _topWords.take(10).toList();
    
    // Calculate streaks
    _calculateStreaks();
  }

  void _calculateStreaks() {
    if (_entries.isEmpty) {
      _currentStreak = 0;
      _longestStreak = 0;
      return;
    }

    // Sort entries by date
    List<DateTime> dates = _entries.map((e) => DateTime(e.timestamp.year, e.timestamp.month, e.timestamp.day)).toSet().toList();
    dates.sort();

    // Calculate current streak
    DateTime today = DateTime.now();
    DateTime currentDate = DateTime(today.year, today.month, today.day);
    _currentStreak = 0;

    for (int i = dates.length - 1; i >= 0; i--) {
      if (dates[i].difference(currentDate).inDays == _currentStreak * -1) {
        _currentStreak++;
      } else {
        break;
      }
    }

    // Calculate longest streak
    _longestStreak = 0;
    int tempStreak = 1;

    for (int i = 1; i < dates.length; i++) {
      if (dates[i].difference(dates[i - 1]).inDays == 1) {
        tempStreak++;
      } else {
        _longestStreak = max(_longestStreak, tempStreak);
        tempStreak = 1;
      }
    }
    _longestStreak = max(_longestStreak, tempStreak);
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    String? subtitle,
    int delay = 0,
  }) {
    return AnimatedBuilder(
      animation: _cardAnimationController,
      builder: (context, child) {
        final animationValue = CurvedAnimation(
          parent: _cardAnimationController,
          curve: Interval(delay * 0.1, 1.0, curve: Curves.easeOutCubic),
        ).value.clamp(0.0, 1.0);
        
        return Transform.scale(
          scale: animationValue,
          child: Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.1),
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
              border: Border.all(color: color.withOpacity(0.2), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, color: color, size: 24),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle != null) ...[
                  SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildWordCloud() {
    if (_topWords.isEmpty) {
      return Container(
        height: 200,
        child: Center(
          child: Text(
            'No words to analyze yet',
            style: TextStyle(color: Colors.grey[500]),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cloud, color: Colors.purple[400], size: 24),
              SizedBox(width: 8),
              Text(
                'Most Used Words',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple[800],
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _topWords.take(15).map((entry) {
              final intensity = (entry.value / _topWords.first.value).clamp(0.3, 1.0);
              final fontSize = 12 + (intensity * 8);
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.purple.withOpacity(0.1 * intensity + 0.05),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.purple.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      entry.key,
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                        color: Colors.purple[700],
                      ),
                    ),
                    SizedBox(width: 4),
                    Text(
                      '${entry.value}',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.purple[500],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyChart() {
    if (_entriesPerMonth.isEmpty) {
      return Container(
        height: 200,
        child: Center(
          child: Text(
            'No monthly data available',
            style: TextStyle(color: Colors.grey[500]),
          ),
        ),
      );
    }

    final sortedMonths = _entriesPerMonth.entries.toList()
      ..sort((a, b) {
        DateTime dateA = DateFormat('MMM yyyy').parse(a.key);
        DateTime dateB = DateFormat('MMM yyyy').parse(b.key);
        return dateA.compareTo(dateB);
      });

    final maxEntries = sortedMonths.map((e) => e.value).reduce(max);

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bar_chart, color: Colors.blue[400], size: 24),
              SizedBox(width: 8),
              Text(
                'Writing Activity',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple[800],
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: sortedMonths.take(6).map((entry) {
                final height = (entry.value / maxEntries) * 100;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${entry.value}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.purple[600],
                          ),
                        ),
                        SizedBox(height: 4),
                        Container(
                          width: 24,
                          height: height.clamp(20.0, 100.0),
                          decoration: BoxDecoration(
                            color: Colors.purple[300],
                            borderRadius: BorderRadius.circular(4),
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Colors.purple[400]!, Colors.purple[200]!],
                            ),
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          entry.key.split(' ')[0],
                          style: TextStyle(
                            fontSize: 9,
                            color: Colors.grey[600],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickInsights() {
    List<String> insights = [];
    
    if (_currentStreak > 7) {
      insights.add("🔥 Amazing! You're on a ${_currentStreak}-day writing streak!");
    } else if (_currentStreak > 0) {
      insights.add("✨ Keep it up! You're on a ${_currentStreak}-day streak.");
    }
    
    if (_averageWordsPerEntry > 100) {
      insights.add("📝 You write detailed entries with an average of ${_averageWordsPerEntry.round()} words!");
    }
    
    if (_topWords.isNotEmpty) {
      insights.add("💭 Your most used word is '${_topWords.first.key}' (used ${_topWords.first.value} times)");
    }
    
    if (insights.isEmpty) {
      insights.add("🌟 Start writing more to unlock insights about your journaling patterns!");
    }

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb, color: Colors.orange[400], size: 24),
              SizedBox(width: 8),
              Text(
                'Quick Insights',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple[800],
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          ...insights.map((insight) => Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: Colors.purple[300],
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    insight,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[700],
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          )).toList(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.purple[50],
      appBar: AppBar(
        title: Text(
          'Dashboard',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.purple[800],
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.purple[600]),
            onPressed: () {
              _loadAndAnalyzeEntries();
              _animationController.reset();
              _cardAnimationController.reset();
              _animationController.forward();
              _cardAnimationController.forward();
            },
          ),
        ],
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SlideTransition(
          position: _slideAnimation,
          child: RefreshIndicator(
            onRefresh: () async {
              _loadAndAnalyzeEntries();
            },
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Welcome message
                  Container(
                    padding: EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.purple[400]!, Colors.purple[600]!],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Journal Analytics',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Discover insights from your writing journey',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.white.withOpacity(0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.analytics,
                          size: 40,
                          color: Colors.white.withOpacity(0.8),
                        ),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 24),
                  
                  // Stats Grid
                  GridView.count(
                    shrinkWrap: true,
                    physics: NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.1,
                    children: [
                      _buildStatCard(
                        title: 'Total Entries',
                        value: _totalEntries.toString(),
                        icon: Icons.book,
                        color: Colors.blue[400]!,
                        delay: 0,
                      ),
                      _buildStatCard(
                        title: 'Total Words',
                        value: _totalWords.toString(),
                        icon: Icons.text_fields,
                        color: Colors.green[400]!,
                        delay: 1,
                      ),
                      _buildStatCard(
                        title: 'Current Streak',
                        value: '${_currentStreak}d',
                        icon: Icons.local_fire_department,
                        color: Colors.orange[400]!,
                        subtitle: 'Longest: ${_longestStreak}d',
                        delay: 2,
                      ),
                      _buildStatCard(
                        title: 'Avg Words/Entry',
                        value: _averageWordsPerEntry.round().toString(),
                        icon: Icons.analytics,
                        color: Colors.purple[400]!,
                        delay: 3,
                      ),
                    ],
                  ),
                  
                  SizedBox(height: 24),
                  
                  // Word Cloud
                  _buildWordCloud(),
                  
                  SizedBox(height: 20),
                  
                  // Monthly Chart
                  _buildMonthlyChart(),
                  
                  SizedBox(height: 20),
                  
                  // Quick Insights
                  _buildQuickInsights(),
                  
                  SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}