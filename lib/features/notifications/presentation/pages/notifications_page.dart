import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'package:streamsync_lite/core/di/injection.dart';
import 'package:streamsync_lite/data/repositories/notifications_repository.dart';
import 'package:streamsync_lite/core/services/push_notification_service.dart';
import 'package:streamsync_lite/features/video_player/presentation/pages/video_player_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationsPage extends StatefulWidget {
  final ValueChanged<int>? onUnreadCountChanged;
  final GlobalKey<NotificationsPageState>? pageKey;
  
  const NotificationsPage({super.key, this.onUnreadCountChanged, this.pageKey});

  @override
  State<NotificationsPage> createState() => NotificationsPageState();
}

class NotificationsPageState extends State<NotificationsPage> with WidgetsBindingObserver {

  final NotificationsRepository _notificationsRepo = getIt<NotificationsRepository>();
  final PushNotificationService _pushService = getIt<PushNotificationService>();
  final RefreshController _refreshController = RefreshController(initialRefresh: false);
  final List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _userId;
  int _unreadCount = 0;
  DateTime? _lastRefreshTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserId();
    // Listen for new notifications
    _pushService.onNotificationReceived = _refreshNotifications;
  }
  
  void _refreshNotifications() {
    if (_userId != null && mounted) {
      _loadNotifications(forceRefresh: true);
    }
  }
  
  // Public method to refresh when tab is selected
  void refreshOnTabSelected() {
    if (_userId != null && mounted) {
      // Only refresh if it's been more than 2 seconds since last refresh
      final now = DateTime.now();
      if (_lastRefreshTime == null || 
          now.difference(_lastRefreshTime!).inSeconds > 2) {
        _loadNotifications(forceRefresh: true);
        _lastRefreshTime = now;
      }
    }
  }

  Future<void> _loadUserId() async {
    final prefs = await SharedPreferences.getInstance();
    _userId = prefs.getString('user_id');
    if (_userId != null) {
      await _loadNotifications();
      _updateBadgeCount();
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = 'User not logged in';
      });
    }
  }

  Future<void> _loadNotifications({bool forceRefresh = false}) async {
    if (_userId == null) return;
    
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    
    try {
      // Use offline-first repository (loads from cache first, then syncs)
      final notifications = await _notificationsRepo.getNotifications(
        limit: 50,
        forceRefresh: forceRefresh,
        userId: _userId!,
      );
      
      // Parse date strings to DateTime objects
      final parsedNotifications = notifications.map((notification) {
        final notificationMap = Map<String, dynamic>.from(notification);
        
        // Parse createdAt if it's a string
        if (notificationMap['createdAt'] != null) {
          if (notificationMap['createdAt'] is String) {
            try {
              notificationMap['createdAt'] = DateTime.parse(notificationMap['createdAt'] as String);
            } catch (e) {
              notificationMap['createdAt'] = DateTime.now();
            }
          }
        } else {
          notificationMap['createdAt'] = DateTime.now();
        }
        
        // Parse receivedAt if it's a string
        if (notificationMap['receivedAt'] != null && notificationMap['receivedAt'] is String) {
          try {
            notificationMap['receivedAt'] = DateTime.parse(notificationMap['receivedAt'] as String);
          } catch (e) {
            notificationMap['receivedAt'] = null;
          }
        }
        
        return notificationMap;
      }).toList();
      
      setState(() {
        _notifications.clear();
        _notifications.addAll(parsedNotifications);
        _isLoading = false;
        _lastRefreshTime = DateTime.now();
      });
      
      _updateBadgeCount();
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
    _refreshController.refreshCompleted();
  }

  Future<void> _updateBadgeCount() async {
    if (_userId == null) return;
    
    final count = await _notificationsRepo.getUnreadCount(_userId!);
    setState(() {
      _unreadCount = count;
    });
    
    // Notify parent widget of unread count change
    widget.onUnreadCountChanged?.call(count);
    
    // Update badge on device
    await _pushService.updateBadgeCount(count);
  }

  Future<void> _deleteNotification(String id) async {
    if (_userId == null) return;
    
    try {
      // Delete locally first (optimistic UI), then sync
      await _notificationsRepo.deleteNotification(_userId!, id);
      
      setState(() {
        _notifications.removeWhere((n) => n['id'] == id);
      });
      
      _updateBadgeCount();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notification deleted'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _markAsRead(String id) async {
    if (_userId == null) return;
    
    try {
      // Mark as read locally first, then sync
      await _notificationsRepo.markAsRead(_userId!, id);
      
      setState(() {
        final index = _notifications.indexWhere((n) => n['id'] == id);
        if (index != -1) {
          _notifications[index]['isRead'] = true;
        }
      });
      
      _updateBadgeCount();
    } catch (e) {
      debugPrint('Error marking as read: $e');
    }
  }

  Future<void> _markAllAsRead() async {
    if (_userId == null) return;
    
    try {
      // Mark all as read locally first, then sync
      await _notificationsRepo.markAllAsRead(_userId!);
      
      setState(() {
        for (var n in _notifications) {
          n['isRead'] = true;
        }
      });
      
      _updateBadgeCount();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All notifications marked as read'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  IconData _getNotificationIcon(String? type) {
    switch (type) {
      case 'video':
        return Icons.play_circle_outline;
      case 'system':
        return Icons.info_outline;
      case 'update':
        return Icons.update;
      default:
        return Icons.notifications_outlined;
    }
  }

  void _navigateToLinkedContent(Map<String, dynamic> notification) {
    final metadata = notification['metadata'];
    if (metadata == null) return;
    
    // Handle metadata as both Map and String (JSON)
    Map<String, dynamic>? metadataMap;
    if (metadata is Map) {
      metadataMap = metadata as Map<String, dynamic>;
    } else if (metadata is String) {
      try {
        metadataMap = Map<String, dynamic>.from(
          jsonDecode(metadata) as Map,
        );
      } catch (e) {
        debugPrint('Error parsing metadata: $e');
        return;
      }
    }
    
    if (metadataMap == null) return;
    
    // Navigate to video if videoId is present
    final videoId = metadataMap['videoId'] as String?;
    if (videoId != null && videoId.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VideoPlayerPage(
            videoId: videoId,
            title: notification['title'] ?? 'Video',
            description: notification['body'],
          ),
        ),
      );
      return;
    }
    
    // Handle other link types if needed
    final link = metadataMap['link'] as String?;
    if (link != null && link.isNotEmpty) {
      // Could open URL in browser or navigate to other screens
      debugPrint('Notification link: $link');
    }
  }

  String _formatTime(dynamic date) {
    // Handle both DateTime and String types
    DateTime? dateTime;
    if (date == null) {
      return 'Just now';
    } else if (date is DateTime) {
      dateTime = date;
    } else if (date is String) {
      try {
        dateTime = DateTime.parse(date);
      } catch (e) {
        return 'Just now';
      }
    } else {
      return 'Just now';
    }
    
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 7) {
      return DateFormat('MMM d').format(dateTime);
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inSeconds > 10) {
      return '${difference.inSeconds}s ago';
    } else {
      return 'Just now';
    }
  }

  void _showNotificationDetails(Map<String, dynamic> notification) {
    final title = notification['title'] ?? 'Notification';
    final body = notification['body'] ?? '';
    final type = notification['type'] ?? 'general';
    final metadata = notification['metadata'];
    final createdAt = notification['createdAt'];
    final receivedAt = notification['receivedAt'];
    
    // Use receivedAt if available, otherwise use createdAt
    DateTime? displayDate;
    if (receivedAt != null) {
      if (receivedAt is DateTime) {
        displayDate = receivedAt;
      } else if (receivedAt is String) {
        try {
          displayDate = DateTime.parse(receivedAt);
        } catch (e) {
          displayDate = createdAt is DateTime ? createdAt : null;
        }
      }
    } else if (createdAt != null) {
      if (createdAt is DateTime) {
        displayDate = createdAt;
      } else if (createdAt is String) {
        try {
          displayDate = DateTime.parse(createdAt);
        } catch (e) {
          displayDate = null;
        }
      }
    }
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              _getNotificationIcon(type),
              color: Theme.of(context).primaryColor,
              size: 24,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (displayDate != null) ...[
                Text(
                  'Time: ${_formatTime(displayDate)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Date: ${DateFormat('MMM d, yyyy • h:mm a').format(displayDate)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              const Text(
                'Message',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: const TextStyle(fontSize: 14),
              ),
              if (metadata != null) ...[
                const SizedBox(height: 16),
                const Text(
                  'Type',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  type,
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (metadata != null)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _navigateToLinkedContent(notification);
              },
              child: const Text('Open Content'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('Notifications'),
            if (_unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$_unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (_notifications.any((n) => !(n['isRead'] ?? false)))
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Error loading notifications',
                        style: TextStyle(color: Colors.grey[600], fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[500], fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadNotifications,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _notifications.isEmpty
                  ? SmartRefresher(
                      controller: _refreshController,
                      onRefresh: () => _loadNotifications(forceRefresh: true),
                      enablePullDown: true,
                      header: const WaterDropMaterialHeader(),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.notifications_none,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No notifications',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => _loadNotifications(forceRefresh: true),
                              child: const Text('Refresh'),
                            ),
                          ],
                        ),
                      ),
                    )
              : SmartRefresher(
                  controller: _refreshController,
                  onRefresh: () => _loadNotifications(forceRefresh: true),
                  enablePullDown: true,
                  header: const WaterDropMaterialHeader(),
                  child: ListView.builder(
                    itemCount: _notifications.length,
                    itemBuilder: (context, index) {
                    final notification = _notifications[index];
                    final isRead = notification['isRead'] ?? false;

                    return Slidable(
                      endActionPane: ActionPane(
                        motion: const StretchMotion(),
                        children: [
                          SlidableAction(
                            onPressed: (_) => _deleteNotification(notification['id']),
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            icon: Icons.delete,
                            label: 'Delete',
                          ),
                        ],
                      ),
                      child: InkWell(
                        onTap: () {
                          if (!(notification['isRead'] ?? false)) {
                            _markAsRead(notification['id'] as String);
                          }
                          _showNotificationDetails(notification);
                        },
                        child: Container(
                          color: isRead ? null : Theme.of(context).primaryColor.withOpacity(0.05),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  _getNotificationIcon(notification['type']),
                                  color: Theme.of(context).primaryColor,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            notification['title'] ?? 'Notification',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        if (!isRead)
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: Theme.of(context).primaryColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      notification['body'] ?? '',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatTime(
                                        notification['receivedAt'] ?? notification['createdAt'],
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                  ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshController.dispose();
    // Remove notification listener
    _pushService.onNotificationReceived = null;
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Refresh notifications when app comes to foreground
    if (state == AppLifecycleState.resumed && _userId != null) {
      _loadNotifications(forceRefresh: true);
    }
  }
}

