import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart';
import '../models/journal_entry.dart';

class HistoryPage extends StatefulWidget {
  @override
  _HistoryPageState createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> with TickerProviderStateMixin {
  List<JournalEntry> _entries = [];
  List<JournalEntry> _filteredEntries = [];
  String _searchQuery = '';
  String _selectedFilter = 'All';
  bool _isSearching = false;
  late AnimationController _animationController;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );
    _loadEntries();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _loadEntries() {
    final box = Hive.box<JournalEntry>('journal_entries');
    setState(() {
      _entries = box.values.toList();
      _filteredEntries = _entries;
    });
    _filterEntries();
  }

  void _filterEntries() {
    setState(() {
      _filteredEntries = _entries.where((entry) {
        final matchesSearch = entry.content.toLowerCase().contains(_searchQuery.toLowerCase());
        final matchesFilter = _selectedFilter == 'All' || _matchesDateFilter(entry.timestamp);
        return matchesSearch && matchesFilter;
      }).toList();
    });
  }

  bool _matchesDateFilter(DateTime timestamp) {
    final now = DateTime.now();
    switch (_selectedFilter) {
      case 'Today':
        return timestamp.day == now.day && 
               timestamp.month == now.month && 
               timestamp.year == now.year;
      case 'This Week':
        final weekAgo = now.subtract(Duration(days: 7));
        return timestamp.isAfter(weekAgo);
      case 'This Month':
        return timestamp.month == now.month && timestamp.year == now.year;
      default:
        return true;
    }
  }

  String _formatTimestamp(DateTime timestamp) {
    try {
      final now = DateTime.now();
      final difference = now.difference(timestamp);
      
      if (difference.inDays == 0) {
        return 'Today • ${DateFormat('hh:mm a').format(timestamp)}';
      } else if (difference.inDays == 1) {
        return 'Yesterday • ${DateFormat('hh:mm a').format(timestamp)}';
      } else if (difference.inDays < 7) {
        return '${difference.inDays} days ago • ${DateFormat('hh:mm a').format(timestamp)}';
      } else {
        return DateFormat('MMM d, yyyy • hh:mm a').format(timestamp);
      }
    } catch (e) {
      return timestamp.toString();
    }
  }

  Color _getMoodColor(String mood) {
    // Assuming you have mood data in your JournalEntry model
    switch (mood.toLowerCase()) {
      case 'happy': return Colors.yellow[300]!;
      case 'sad': return Colors.blue[300]!;
      case 'angry': return Colors.red[300]!;
      case 'calm': return Colors.green[300]!;
      default: return Colors.grey[300]!;
    }
  }

  Widget _buildSearchBar() {
    return AnimatedContainer(
      duration: Duration(milliseconds: 300),
      height: _isSearching ? 60 : 0,
      child: _isSearching ? Container(
        margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() {
              _searchQuery = value;
            });
            _filterEntries();
          },
          decoration: InputDecoration(
            hintText: 'Search your journal entries...',
            prefixIcon: Icon(Icons.search, color: Colors.purple[400]),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                      });
                      _filterEntries();
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          ),
        ),
      ) : SizedBox.shrink(),
    );
  }

  Widget _buildFilterChips() {
    final filters = ['All', 'Today', 'This Week', 'This Month'];
    
    return Container(
      height: 50,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 16),
        itemCount: filters.length,
        itemBuilder: (context, index) {
          final filter = filters[index];
          final isSelected = filter == _selectedFilter;
          
          return Padding(
            padding: EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(filter),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedFilter = filter;
                });
                _filterEntries();
              },
              selectedColor: Colors.purple[100],
              checkmarkColor: Colors.purple[600],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.book_outlined,
            size: 64,
            color: Colors.grey[400],
          ),
          SizedBox(height: 16),
          Text(
            _searchQuery.isNotEmpty 
                ? 'No entries match your search'
                : 'No journal entries yet',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 8),
          Text(
            _searchQuery.isNotEmpty
                ? 'Try different keywords'
                : 'Start writing your first entry!',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _loadEntries(); // Refresh entries every time the tab is shown
    final reversedEntries = _filteredEntries.reversed.toList();

    return Scaffold(
      backgroundColor: Colors.purple[50],
      appBar: AppBar(
        title: Text('Journal History'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchController.clear();
                  _searchQuery = '';
                  _filterEntries();
                }
              });
            },
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert),
            onSelected: (value) {
              switch (value) {
                case 'export':
                  // Implement export functionality
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Export feature coming soon!')),
                  );
                  break;
                case 'stats':
                  // Navigate to statistics page
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Statistics feature coming soon!')),
                  );
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.download, size: 20),
                    SizedBox(width: 12),
                    Text('Export Entries'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'stats',
                child: Row(
                  children: [
                    Icon(Icons.analytics, size: 20),
                    SizedBox(width: 12),
                    Text('View Statistics'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSearchBar(),
          _buildFilterChips(),
          SizedBox(height: 8),
          Expanded(
            child: reversedEntries.isEmpty
                ? _buildEmptyState()
                : RefreshIndicator(
                    onRefresh: () async {
                      _loadEntries();
                    },
                    child: ListView.builder(
                      padding: EdgeInsets.all(16),
                      itemCount: reversedEntries.length,
                      itemBuilder: (context, index) {
                        final entry = reversedEntries[index];
                        return AnimatedContainer(
                          duration: Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                          margin: EdgeInsets.only(bottom: 12),
                          child: Dismissible(
                            key: Key(entry.hashCode.toString()),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              decoration: BoxDecoration(
                                color: Colors.red[400],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.centerRight,
                              padding: EdgeInsets.only(right: 20),
                              child: Icon(
                                Icons.delete,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            confirmDismiss: (direction) async {
                              return await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text('Delete Entry'),
                                  content: Text('Are you sure you want to delete this journal entry?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(context).pop(false),
                                      child: Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.of(context).pop(true),
                                      child: Text('Delete', style: TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                ),
                              );
                            },
                            onDismissed: (direction) {
                              // Implement delete functionality
                              final box = Hive.box<JournalEntry>('journal_entries');
                              box.delete(entry.key);
                              _loadEntries();
                              
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Entry deleted'),
                                  action: SnackBarAction(
                                    label: 'Undo',
                                    onPressed: () {
                                      // Implement undo functionality if needed
                                    },
                                  ),
                                ),
                              );
                            },
                            child: Hero(
                              tag: 'entry_${entry.hashCode}',
                              child: Card(
                                color: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                elevation: 2,
                                shadowColor: Colors.black.withOpacity(0.1),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    // Navigate to detailed view or edit mode
                                    showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      builder: (context) => _buildEntryDetailModal(entry),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (entry.title != null && entry.title!.isNotEmpty) ...[
                                          Text(
                                            entry.title!,
                                            style: TextStyle(
                                              fontSize: 18,
                                              color: Colors.purple[800],
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                        ],
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              _formatTimestamp(entry.timestamp),
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.purple[400],
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            // Word count indicator
                                            Container(
                                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: Colors.grey[100],
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                '${entry.content.split(' ').length} words',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 10),
                                        Text(
                                          entry.content.length > 150 
                                              ? '${entry.content.substring(0, 150)}...'
                                              : entry.content,
                                          style: TextStyle(
                                            fontSize: 15,
                                            color: Colors.black87,
                                            height: 1.4,
                                          ),
                                        ),
                                        if (entry.content.length > 150)
                                          Padding(
                                            padding: EdgeInsets.only(top: 8),
                                            child: Text(
                                              'Tap to read more',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.purple[400],
                                                fontStyle: FontStyle.italic,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEntryDetailModal(JournalEntry entry) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatTimestamp(entry.timestamp),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.purple[400],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Text(
                  entry.content,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black87,
                    height: 1.6,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}