import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'core/network/lms_websocket_client.dart';
import 'core/sync/sync_engine.dart';
import 'features/chat_screen/controller/chat_controller.dart';
import 'features/chat_screen/screens/chat_screens.dart';
import 'features/courses/screens/my_learning_screen.dart';
import 'features/home/screens/home_screen.dart';
import 'features/profile_screens/screens/profile_screens.dart';

class NavigationMenu extends StatefulWidget {
  const NavigationMenu({super.key});

  @override
  State<NavigationMenu> createState() => _NavigationMenuState();
}

class _NavigationMenuState extends State<NavigationMenu>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;

  final List<Widget> _screens = const [
    HomeScreen(),
    MyLearningScreen(),
    ChatScreens(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (Get.isRegistered<SyncEngine>()) {
        SyncEngine.instance.syncNow();
      }
      if (Get.isRegistered<LmsWebSocketClient>()) {
        LmsWebSocketClient.instance.connect();
      }
      if (Get.isRegistered<ChatController>()) {
        Get.find<ChatController>().flushPendingMessages();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncEngine>();

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      bottomNavigationBar: Obx(() {
        final conflicts = sync.conflictCount.value + sync.rejectedCount.value;
        return NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (i) => setState(() => _selectedIndex = i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded),
              label: 'Explore',
            ),
            const NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Learning',
            ),
            const NavigationDestination(
              icon: Icon(Icons.forum_outlined),
              selectedIcon: Icon(Icons.forum_rounded),
              label: 'Chats',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: conflicts > 0,
                label: Text('$conflicts'),
                child: const Icon(Icons.person_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: conflicts > 0,
                label: Text('$conflicts'),
                child: const Icon(Icons.person_rounded),
              ),
              label: 'Profile',
            ),
          ],
        );
      }),
    );
  }
}
