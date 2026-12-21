import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import 'active_order_screen.dart';
import 'history_screen.dart';
import 'home_menu_screen.dart';
import 'pos_screen.dart';
import 'settings_screen.dart';
import 'shift_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  // 0: Home, 1: Kasir, 2: Pesanan, 3: Riwayat
  int _index = 0;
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
    if (_index == tab) return;
    setState(() => _index = tab);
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
    final size = MediaQuery.sizeOf(context);
    final isTabletLandscape = size.width >= 900 && size.width > size.height;

    if (isTabletLandscape) {
      // Di Tablet Landscape: 0 = Home, 1 = Kasir (Split-Screen), 2 = Riwayat
      final railIndex = _index == 0
          ? 0
          : _index == 3
              ? 2
              : 1;
      final cartWidth = (size.width * 0.34).clamp(360.0, 440.0);

      return Scaffold(
        backgroundColor: Colors.white,
        body: Row(
          children: [
            _TabletNavRail(
              currentIndex: railIndex,
              onTap: (target) {
                if (target == 0) {
                  _goToTab(0);
                } else if (target == 1) {
                  _goToTab(1);
                } else {
                  _goToTab(3);
                }
              },
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.border,
            ),
            Expanded(
              child: IndexedStack(
                index: railIndex,
                children: [
                  HomeMenuScreen(
                    isActive: railIndex == 0,
                    onOpenPos: () => _goToTab(1),
                    onOpenHistory: () => _goToTab(3),
                    onOpenShift: _openShiftScreen,
                    onOpenSettings: _openStoreSettings,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: PosScreen(
                          hideFloatingCartBar: true,
                          onOpenActiveOrderTab: () {},
                          onOpenShiftTab: _openShiftScreen,
                          onOpenProfileTab: _openStoreSettings,
                        ),
                      ),
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppColors.border,
                      ),
                      SizedBox(
                        width: cartWidth,
                        child: ActiveOrderScreen(
                          onOpenCatalogTab: () {},
                          onOpenShiftTab: _openShiftScreen,
                          onOpenProfile: _openStoreSettings,
                        ),
                      ),
                    ],
                  ),
                  HistoryScreen(isActive: railIndex == 2),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final screens = [
      HomeMenuScreen(
        isActive: _index == 0,
        onOpenPos: () => _goToTab(1),
        onOpenHistory: () => _goToTab(3),
        onOpenShift: _openShiftScreen,
        onOpenSettings: _openStoreSettings,
      ),
      PosScreen(
        onOpenActiveOrderTab: () => _goToTab(2),
        onOpenShiftTab: _openShiftScreen,
        onOpenProfileTab: _openStoreSettings,
      ),
      ActiveOrderScreen(
        onOpenCatalogTab: () => _goToTab(1),
        onOpenShiftTab: _openShiftScreen,
        onOpenProfile: _openStoreSettings,
      ),
      HistoryScreen(isActive: _index == 3),
    ];

    return Scaffold(
      backgroundColor: AppColors.paper,
      extendBody: true,
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: _FloatingPillBottomNavBar(
        currentIndex: _index,
        onTap: _goToTab,
      ),
    );
  }
}

class _TabletNavRail extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _TabletNavRail({
    required this.currentIndex,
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
      width: 82,
      color: AppColors.paper,
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'M',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 18,
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: AppColors.amber,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _RailItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Home',
              selected: currentIndex == 0,
              showAlertDot: shiftNeedsOpening,
              onTap: () => onTap(0),
            ),
            const SizedBox(height: 12),
            _RailItem(
              icon: Icons.point_of_sale_outlined,
              activeIcon: Icons.point_of_sale_rounded,
              label: 'Kasir',
              selected: currentIndex == 1,
              badgeCount: cartBadgeCount > 0 ? cartBadgeCount : null,
              onTap: () => onTap(1),
            ),
            const SizedBox(height: 12),
            _RailItem(
              icon: Icons.receipt_long_outlined,
              activeIcon: Icons.receipt_long_rounded,
              label: 'Riwayat',
              selected: currentIndex == 2,
              onTap: () => onTap(2),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final int? badgeCount;
  final bool showAlertDot;
  final VoidCallback onTap;

  const _RailItem({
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
    final fg = selected ? AppColors.navy : AppColors.slate500;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Material(
        color: selected ? AppColors.orangeSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            width: double.infinity,
            height: 62,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(selected ? activeIcon : icon, size: 22, color: fg),
                    if (badgeCount != null)
                      Positioned(
                        top: -5,
                        right: -10,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 16),
                          height: 16,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: AppColors.navy,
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
                            color: AppColors.amber,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.4),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingPillBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _FloatingPillBottomNavBar({
    required this.currentIndex,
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

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x330B0E1D),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    height: 64,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xD915182B),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        _NavItem(
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          label: 'Home',
                          selected: currentIndex == 0,
                          showAlertDot: shiftNeedsOpening,
                          onTap: () => onTap(0),
                        ),
                        _NavItem(
                          icon: Icons.point_of_sale_outlined,
                          activeIcon: Icons.point_of_sale_rounded,
                          label: 'Kasir',
                          selected: currentIndex == 1,
                          onTap: () => onTap(1),
                        ),
                        _NavItem(
                          icon: Icons.shopping_basket_outlined,
                          activeIcon: Icons.shopping_basket_rounded,
                          label: 'Pesanan',
                          selected: currentIndex == 2,
                          badgeCount:
                              cartBadgeCount > 0 ? cartBadgeCount : null,
                          onTap: () => onTap(2),
                        ),
                        _NavItem(
                          icon: Icons.receipt_long_outlined,
                          activeIcon: Icons.receipt_long_rounded,
                          label: 'Riwayat',
                          selected: currentIndex == 3,
                          onTap: () => onTap(3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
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
    final fg = selected ? Colors.white : const Color(0xFFA8AEC0);

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          splashColor: Colors.white.withValues(alpha: 0.10),
          highlightColor: Colors.transparent,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: double.infinity,
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xCC4B5164)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: selected
                  ? Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 0.8,
                    )
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      selected ? activeIcon : icon,
                      size: 21,
                      color: fg,
                    ),
                    if (badgeCount != null)
                      Positioned(
                        top: -4,
                        right: -11,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 16),
                          height: 16,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: AppColors.amber,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$badgeCount',
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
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
                            color: AppColors.amber,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF15182B),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
