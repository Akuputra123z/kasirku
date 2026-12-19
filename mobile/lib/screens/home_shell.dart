import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/menu_group_sheet.dart';
import 'active_order_screen.dart';
import 'history_screen.dart';
import 'pos_screen.dart';
import 'settings_screen.dart';
import 'shift_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  bool _menuSheetOpen = false;
  Timer? _syncTimer;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pos = context.read<PosProvider>();
      pos.loadBootstrap().then((_) {
        if (mounted) {
          pos.syncFromServer();
        }
      });
      _startSyncTimer();
    });
  }

  void _startSyncTimer() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted || !_isForeground) return;
      context.read<PosProvider>().syncFromServer();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground && mounted) {
      context.read<PosProvider>().syncFromServer();
    }
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _goToTab(int tab) {
    if (tab == 3) {
      _openGroupMenu();
      return;
    }
    if (_index == tab) return;
    setState(() => _index = tab);
  }

  Future<void> _openGroupMenu() async {
    if (_menuSheetOpen) return;
    setState(() => _menuSheetOpen = true);
    try {
      await showMenuGroupSheet(
        context,
        onOpenShift: _openShiftScreen,
        onOpenSettings: _openStoreSettings,
      );
    } finally {
      if (mounted) setState(() => _menuSheetOpen = false);
    }
  }

  void _openShiftScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ShiftScreen()),
    );
  }

  void _openStoreSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      PosScreen(
        onOpenActiveOrderTab: () => _goToTab(1),
        onOpenShiftTab: _openShiftScreen,
        onOpenProfileTab: _openStoreSettings,
      ),
      ActiveOrderScreen(
        onOpenCatalogTab: () => _goToTab(0),
        onOpenShiftTab: _openShiftScreen,
        onOpenProfile: _openStoreSettings,
      ),
      HistoryScreen(isActive: _index == 2),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: _CrispBottomNavBar(
        currentIndex: _index,
        menuSheetOpen: _menuSheetOpen,
        onTap: _goToTab,
      ),
    );
  }
}

class _CrispBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final bool menuSheetOpen;
  final ValueChanged<int> onTap;

  const _CrispBottomNavBar({
    required this.currentIndex,
    required this.menuSheetOpen,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cartBadgeCount = context.select<PosProvider, int>(
      (p) => p.totalItems > 0 ? p.totalItems : p.heldOrders.length,
    );
    final shiftNeedsOpening = context.select<PosProvider, bool>(
      (p) => !p.loading && p.activeShift == null,
    );

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(
                icon: Icons.point_of_sale_outlined,
                activeIcon: Icons.point_of_sale_rounded,
                label: 'Kasir',
                selected: !menuSheetOpen && currentIndex == 0,
                onTap: () => onTap(0),
              ),
              _NavItem(
                icon: Icons.shopping_basket_outlined,
                activeIcon: Icons.shopping_basket_rounded,
                label: 'Pesanan',
                selected: !menuSheetOpen && currentIndex == 1,
                badgeCount: cartBadgeCount > 0 ? cartBadgeCount : null,
                onTap: () => onTap(1),
              ),
              _NavItem(
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long_rounded,
                label: 'Riwayat',
                selected: !menuSheetOpen && currentIndex == 2,
                onTap: () => onTap(2),
              ),
              _NavItem(
                icon: Icons.grid_view_outlined,
                activeIcon: Icons.grid_view_rounded,
                label: 'Menu',
                selected: menuSheetOpen,
                showAlertDot: shiftNeedsOpening,
                onTap: () => onTap(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final int? badgeCount;
  final bool showAlertDot;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    this.badgeCount,
    this.showAlertDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.orange : AppColors.slate500;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.orange.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  selected ? activeIcon : icon,
                  size: 22,
                  color: color,
                ),
                if (badgeCount != null)
                  Positioned(
                    top: -4,
                    right: -10,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 16),
                      height: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                else if (showAlertDot)
                  Positioned(
                    top: -1,
                    right: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.4),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
