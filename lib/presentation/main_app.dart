import 'package:flutter/material.dart';
import 'package:streamsync_lite/features/home/presentation/pages/home_feed_page.dart';
import 'package:streamsync_lite/features/notifications/presentation/pages/notifications_page.dart';
import 'package:streamsync_lite/features/downloads/presentation/pages/downloads_page.dart';
import 'package:streamsync_lite/features/profile/presentation/pages/profile_page.dart';
import 'package:badges/badges.dart' as badges;

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  int _currentIndex = 0;
  int _unreadNotificationCount = 0;
  final GlobalKey<NotificationsPageState> _notificationsPageKey = GlobalKey<NotificationsPageState>();

  List<Widget> get _pages => [
    const HomeFeedPage(),
    NotificationsPage(
      key: _notificationsPageKey,
      onUnreadCountChanged: (count) {
        setState(() {
          _unreadNotificationCount = count;
        });
      },
    ),
    const DownloadsPage(),
    const ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
          // Refresh notifications when notifications tab is selected
          if (index == 1) {
            _notificationsPageKey.currentState?.refreshOnTabSelected();
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: _unreadNotificationCount > 0
                ? badges.Badge(
                    badgeContent: Text(
                      _unreadNotificationCount > 99 ? '99+' : _unreadNotificationCount.toString(),
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                    child: const Icon(Icons.notifications_outlined),
                  )
                : const Icon(Icons.notifications_outlined),
            selectedIcon: const Icon(Icons.notifications),
            label: 'Notifications',
          ),
          const NavigationDestination(
            icon: Icon(Icons.download_outlined),
            selectedIcon: Icon(Icons.download),
            label: 'Downloads',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

