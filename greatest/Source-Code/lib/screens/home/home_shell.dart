import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Main application shell with persistent bottom navigation and drawer.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// Maps the 5 primary bottom-bar tabs to their StatefulShellBranch indices.
  static const List<int> _bottomBranchIndices = <int>[0, 1, 2, 3, 6];

  static const List<NavigationDestination> _destinations =
      <NavigationDestination>[
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.compress_outlined),
          selectedIcon: Icon(Icons.compress),
          label: 'Compress',
        ),
        NavigationDestination(
          icon: Icon(Icons.photo_camera_outlined),
          selectedIcon: Icon(Icons.photo_camera),
          label: 'Camera',
        ),
        NavigationDestination(
          icon: Icon(Icons.photo_library_outlined),
          selectedIcon: Icon(Icons.photo_library),
          label: 'Gallery',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings),
          label: 'Settings',
        ),
      ];

  int _selectedBottomIndex() {
    final int idx = _bottomBranchIndices.indexOf(navigationShell.currentIndex);
    return idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: NavigationDrawer(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (int branchIndex) {
          Navigator.of(context).pop();
          navigationShell.goBranch(
            branchIndex,
            initialLocation: branchIndex == navigationShell.currentIndex,
          );
        },
        children: const <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(28, 20, 16, 10),
            child: Text(
              'ClutterX',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: Text('Home'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.compress_outlined),
            selectedIcon: Icon(Icons.compress),
            label: Text('Smart Compression'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.photo_camera_outlined),
            selectedIcon: Icon(Icons.photo_camera),
            label: Text('Camera'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: Text('Gallery Optimizer'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.restore_from_trash_outlined),
            selectedIcon: Icon(Icons.restore_from_trash),
            label: Text('Recovery'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.history),
            selectedIcon: Icon(Icons.history),
            label: Text('History'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: Text('Settings'),
          ),
          Divider(indent: 28, endIndent: 28),
          NavigationDrawerDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: Text('Clutter Items'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.category_outlined),
            selectedIcon: Icon(Icons.category),
            label: Text('Categories'),
          ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedBottomIndex(),
        destinations: _destinations,
        onDestinationSelected: (int index) {
          final int branchIndex = _bottomBranchIndices[index];
          navigationShell.goBranch(
            branchIndex,
            initialLocation: branchIndex == navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}
