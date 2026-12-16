import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

void main() => runApp(const DairyTrackApp());

class DairyTrackApp extends StatelessWidget {
  const DairyTrackApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DairyTrack', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: const Color(0xFFF5F7F5),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B45)),
      textTheme: GoogleFonts.manropeTextTheme()),
    home: const AppShell(),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override State<AppShell> createState() => _AppShellState();
}
class _AppShellState extends State<AppShell> {
  int selected = 0;
  final pages = const [DashboardPage(), SimplePage('My cows', Icons.pets_rounded), SimplePage('Milk records', Icons.water_drop_rounded), SimplePage('Customers & sales', Icons.storefront_rounded), SimplePage('More', Icons.grid_view_rounded)];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: pages[selected]),
    bottomNavigationBar: NavigationBar(selectedIndex: selected, onDestinationSelected: (i) => setState(() => selected = i),
      backgroundColor: Colors.white, indicatorColor: const Color(0xFFDDEFE5),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), selectedIcon: Icon(Icons.space_dashboard_rounded), label: 'Home'),
        NavigationDestination(icon: Icon(Icons.pets_outlined), selectedIcon: Icon(Icons.pets_rounded), label: 'Cows'),
        NavigationDestination(icon: Icon(Icons.water_drop_outlined), selectedIcon: Icon(Icons.water_drop_rounded), label: 'Milk'),
        NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront_rounded), label: 'Sales'),
        NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'More'),
      ]),
  );
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});
  @override Widget build(BuildContext context) {
    final date = DateFormat('EEEE, d MMMM yyyy').format(DateTime.now());
    return CustomScrollView(slivers: [SliverPadding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      sliver: SliverList(delegate: SliverChildListDelegate([
        Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFF176B45), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.agriculture_rounded, color: Colors.white, size: 25)),
          const SizedBox(width: 11),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('DairyTrack', style: GoogleFonts.manrope(fontSize: 19, fontWeight: FontWeight.w800, color: const Color(0xFF173D2C))), Text('YOUR FARM, IN CONTROL', style: GoogleFonts.manrope(fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w700, color: Colors.grey[600]))]),
          const Spacer(), IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none_rounded)), const CircleAvatar(backgroundColor: Color(0xFFE2EFE7), child: Icon(Icons.person_outline_rounded, color: Color(0xFF176B45))),
        ]),
        const SizedBox(height: 26),
        Text('Good morning 👋', style: GoogleFonts.manrope(fontSize: 25, fontWeight: FontWeight.w800, color: const Color(0xFF173D2C))),
        const SizedBox(height: 3), Text(date, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
        const SizedBox(height: 20),
        Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF145B3B), Color(0xFF238357)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: const Color(0xFF176B45).withValues(alpha: .18), blurRadius: 20, offset: const Offset(0, 9))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Icon(Icons.water_drop_rounded, color: Colors.white70, size: 17), const SizedBox(width: 7), Text("TODAY'S MILK PRODUCTION", style: GoogleFonts.manrope(color: Colors.white70, fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w700)), const Spacer(), const Icon(Icons.trending_up_rounded, color: Color(0xFFB8F0CB))]),
            const SizedBox(height: 9), Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('0.0', style: GoogleFonts.manrope(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w800, height: 1)), const SizedBox(width: 8), const Padding(padding: EdgeInsets.only(bottom: 5), child: Text('litres', style: TextStyle(color: Colors.white70, fontSize: 14)))]),
            const SizedBox(height: 18), Container(height: 1, color: Colors.white24), const SizedBox(height: 13),
            Row(children: [session('Morning'), session('Afternoon'), session('Evening')]),
          ])),
        const SizedBox(height: 22),
        Row(children: [Text('Farm overview', style: GoogleFonts.manrope(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF173D2C))), const Spacer(), Text('VIEW REPORT', style: GoogleFonts.manrope(fontSize: 10, fontWeight: FontWeight.w800, color: const Color(0xFF176B45), letterSpacing: .7))]),
        const SizedBox(height: 12),
        const Row(children: [Expanded(child: MetricCard(icon: Icons.pets_rounded, label: 'Total cows', value: '0', foot: 'Registered herd', tint: Color(0xFFE8F1FF), iconColor: Color(0xFF4779B8))), SizedBox(width: 11), Expanded(child: MetricCard(icon: Icons.local_drink_rounded, label: 'Milk sold', value: '0 L', foot: 'Today', tint: Color(0xFFFFF1DE), iconColor: Color(0xFFC58A35)))]),
        const SizedBox(height: 11),
        const Row(children: [Expanded(child: MetricCard(icon: Icons.payments_rounded, label: 'Sales today', value: 'KSh 0', foot: 'Recorded sales', tint: Color(0xFFE5F4EB), iconColor: Color(0xFF238357))), SizedBox(width: 11), Expanded(child: MetricCard(icon: Icons.account_balance_wallet_rounded, label: 'Outstanding', value: 'KSh 0', foot: 'Customer balances', tint: Color(0xFFF3EAFE), iconColor: Color(0xFF8B65B7)))]),
        const SizedBox(height: 24), Text('Quick actions', style: GoogleFonts.manrope(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF173D2C))),
        const SizedBox(height: 12), Row(children: [Expanded(child: QuickAction(icon: Icons.add_circle_outline_rounded, label: 'Record milk')), const SizedBox(width: 10), Expanded(child: QuickAction(icon: Icons.pets_rounded, label: 'Add cow')), const SizedBox(width: 10), Expanded(child: QuickAction(icon: Icons.receipt_long_rounded, label: 'New sale'))]),
        const SizedBox(height: 23),
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE9EEE9))),
          child: Row(children: [Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFE6F3EA), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.offline_bolt_rounded, color: Color(0xFF176B45))), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Your farm data stays on this phone', style: GoogleFonts.manrope(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF173D2C))), const SizedBox(height: 3), Text('DairyTrack works offline. Your records are available even without internet.', style: TextStyle(fontSize: 10, height: 1.4, color: Colors.grey[600]))])), const Icon(Icons.verified_user_outlined, color: Color(0xFF238357))])),
      ])))]);
  }
  Widget session(String name) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: const TextStyle(color: Colors.white70, fontSize: 10)), const SizedBox(height: 3), Text('—', style: GoogleFonts.manrope(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15))]));
}

class MetricCard extends StatelessWidget {
  final IconData icon; final String label, value, foot; final Color tint, iconColor;
  const MetricCard({super.key, required this.icon, required this.label, required this.value, required this.foot, required this.tint, required this.iconColor});
  @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFEBEFEB))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 34, height: 34, decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(11)), child: Icon(icon, size: 18, color: iconColor)), const SizedBox(height: 13), Text(value, style: GoogleFonts.manrope(fontSize: 20, fontWeight: FontWeight.w800, color: const Color(0xFF173D2C))), const SizedBox(height: 2), Text(label, style: GoogleFonts.manrope(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF52645A))), Text(foot, style: TextStyle(fontSize: 9, color: Colors.grey[500]))]));
}
class QuickAction extends StatelessWidget {
  final IconData icon; final String label;
  const QuickAction({super.key, required this.icon, required this.label});
  @override Widget build(BuildContext context) => Material(color: Colors.white, borderRadius: BorderRadius.circular(16), child: InkWell(onTap: () {}, borderRadius: BorderRadius.circular(16),
    child: Container(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 7), decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFEBEFEB))),
      child: Column(children: [Icon(icon, color: const Color(0xFF176B45), size: 22), const SizedBox(height: 8), Text(label, textAlign: TextAlign.center, style: GoogleFonts.manrope(fontSize: 10, fontWeight: FontWeight.w800, color: const Color(0xFF355444)))]))));
}
class SimplePage extends StatelessWidget {
  final String title; final IconData icon;
  const SimplePage(this.title, this.icon, {super.key});
  @override Widget build(BuildContext context) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 48, color: const Color(0xFF176B45)), const SizedBox(height: 12), Text(title, style: GoogleFonts.manrope(fontSize: 20, fontWeight: FontWeight.w800)), const SizedBox(height: 5), Text('This section is being built next.', style: TextStyle(color: Colors.grey[600]))]));
}
