import 'package:flutter/material.dart';

import 'cows/cows.dart';
import 'finance/finance.dart';
import 'home_page.dart';
import 'milk/milk.dart';
import 'sales/sales.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.onLock});
  final VoidCallback onLock;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  void go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    // Pages are rebuilt on tab switch so every tab shows fresh numbers.
    final pages = [
      HomePage(onNavigate: go, onLock: widget.onLock),
      const CowsPage(),
      const MilkPage(),
      const SalesPage(),
      const FinancePage(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), selectedIcon: Icon(Icons.space_dashboard_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.pets_outlined), selectedIcon: Icon(Icons.pets_rounded), label: 'Cows'),
          NavigationDestination(icon: Icon(Icons.water_drop_outlined), selectedIcon: Icon(Icons.water_drop_rounded), label: 'Milk'),
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront_rounded), label: 'Sales'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet_rounded), label: 'Finance'),
        ],
      ),
    );
  }
}
