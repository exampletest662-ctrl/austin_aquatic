import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../services/auth_service.dart';

import 'login_screen.dart';
import 'inventory_screen.dart';
import 'purchases/purchases_screen.dart';
import 'suppliers/suppliers_screen.dart';
import 'sales/sales_screen.dart';
import 'expenses/expenses_screen.dart';
import 'reports/reports_screen.dart';

class DashboardScreen extends StatefulWidget {
  final Map<String, dynamic> profile;

  const DashboardScreen({super.key, required this.profile});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  bool _loading = true;
  String? _loadError;

  double _todaySales = 0;
  double _todayExpenses = 0;
  double _todayProfit = 0;
  int _totalProducts = 0;

  List<Map<String, dynamic>> _recentSales = [];

  String get _name =>
      widget.profile['full_name']?.toString().trim().isNotEmpty == true
      ? widget.profile['full_name'].toString()
      : 'User';

  String get _role => widget.profile['role']?.toString() ?? 'staff';

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  String _dateKey(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  double _toDouble(dynamic value) {
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';

  Future<void> _loadDashboard() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }

    try {
      // Use local calendar-day boundaries, converted to UTC for timestamptz.
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final startOfTomorrow = startOfDay.add(const Duration(days: 1));
      final todayKey = _dateKey(now);

      final salesResponse = await _supabase
          .from('sales')
          .select('id, customer_name, total_amount, sale_date, status')
          .eq('status', 'completed')
          .gte('sale_date', startOfDay.toUtc().toIso8601String())
          .lt('sale_date', startOfTomorrow.toUtc().toIso8601String())
          .order('sale_date', ascending: false);

      final todaySalesRows = List<Map<String, dynamic>>.from(salesResponse);

      final salesTotal = todaySalesRows.fold<double>(
        0,
        (sum, sale) => sum + _toDouble(sale['total_amount']),
      );

      // Gross profit is calculated from the cost and selling-price snapshots
      // stored on each sale item, then operating expenses are deducted.
      double grossProfit = 0;
      if (todaySalesRows.isNotEmpty) {
        final saleIds = todaySalesRows
            .map((sale) => sale['id'].toString())
            .toList();

        final itemsResponse = await _supabase
            .from('sale_items')
            .select('sale_id, line_total, line_cost')
            .inFilter('sale_id', saleIds);

        for (final item in itemsResponse) {
          grossProfit +=
              _toDouble(item['line_total']) - _toDouble(item['line_cost']);
        }
      }

      final expenseResponse = await _supabase
          .from('expenses')
          .select('amount')
          .eq('expense_date', todayKey);

      final todayExpenseRows = List<Map<String, dynamic>>.from(expenseResponse);

      final expensesTotal = todayExpenseRows.fold<double>(
        0,
        (sum, expense) => sum + _toDouble(expense['amount']),
      );

      final productsResponse = await _supabase
          .from('products')
          .select('id')
          .eq('is_active', true);

      final productCount = productsResponse.length;

      final recentResponse = await _supabase
          .from('sales')
          .select(
            'id, customer_name, total_amount, sale_date, cash_amount, upi_amount, status',
          )
          .eq('status', 'completed')
          .order('sale_date', ascending: false)
          .limit(5);

      if (!mounted) return;

      setState(() {
        _todaySales = salesTotal;
        _todayExpenses = expensesTotal;
        _todayProfit = grossProfit - expensesTotal;
        _totalProducts = productCount;
        _recentSales = List<Map<String, dynamic>>.from(recentResponse);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _loadError = e.toString();
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Dashboard could not load: $e')));
    }
  }

  Future<void> _logout(BuildContext context) async {
    try {
      await AuthService.logout();

      if (!context.mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Logout failed: $e')));
    }
  }

  Future<void> _openPage(BuildContext context, Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    if (mounted) {
      _loadDashboard();
    }
  }

  void _openReports(BuildContext context) {
    _openPage(context, const ReportsScreen());
  }

  void _openExpenses(BuildContext context) {
    _openPage(context, const ExpensesScreen());
  }

  void _openSales(BuildContext context) {
    _openPage(context, const SalesScreen());
  }

  void _openInventory(BuildContext context) {
    _openPage(context, const InventoryScreen());
  }

  void _openPurchases(BuildContext context) {
    _openPage(context, const PurchasesScreen());
  }

  void _openSuppliers(BuildContext context) {
    _openPage(context, const SuppliersScreen());
  }

  void _showMoreOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'More Modules',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 15),
                ListTile(
                  leading: const Icon(
                    Icons.local_shipping_outlined,
                    color: AppTheme.oceanBlue,
                  ),
                  title: const Text(
                    'Purchases',
                    style: TextStyle(color: Colors.white),
                  ),
                  subtitle: const Text(
                    'Purchase history and new purchases',
                    style: TextStyle(color: AppTheme.secondaryText),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openPurchases(context);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.people_outline,
                    color: AppTheme.oceanBlue,
                  ),
                  title: const Text(
                    'Suppliers',
                    style: TextStyle(color: Colors.white),
                  ),
                  subtitle: const Text(
                    'Manage supplier information',
                    style: TextStyle(color: AppTheme.secondaryText),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openSuppliers(context);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.receipt_long_outlined,
                    color: AppTheme.orange,
                  ),
                  title: const Text(
                    'Expenses',
                    style: TextStyle(color: Colors.white),
                  ),
                  subtitle: const Text(
                    'Track business expenses',
                    style: TextStyle(color: AppTheme.secondaryText),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openExpenses(context);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.bar_chart_rounded,
                    color: AppTheme.oceanBlue,
                  ),
                  title: const Text(
                    'Reports',
                    style: TextStyle(color: Colors.white),
                  ),
                  subtitle: const Text(
                    'Sales, profit and business performance',
                    style: TextStyle(color: AppTheme.secondaryText),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openReports(context);
                  },
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatSaleDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '-';

    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} • '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildRecentSales() {
    if (_recentSales.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              color: AppTheme.secondaryText,
              size: 38,
            ),
            SizedBox(height: 10),
            Text(
              'No sales recorded yet',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 5),
            Text(
              'Your recent sales will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.secondaryText, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        children: _recentSales.map((sale) {
          final customer =
              (sale['customer_name']?.toString().trim().isNotEmpty ?? false)
              ? sale['customer_name'].toString()
              : 'Walk-in customer';

          return ListTile(
            onTap: () => _openSales(context),
            leading: CircleAvatar(
              backgroundColor: AppTheme.navy,
              child: const Icon(
                Icons.receipt_long_outlined,
                color: AppTheme.oceanBlue,
              ),
            ),
            title: Text(
              customer,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              _formatSaleDate(sale['sale_date']),
              style: const TextStyle(
                color: AppTheme.secondaryText,
                fontSize: 11,
              ),
            ),
            trailing: Text(
              _money(_toDouble(sale['total_amount'])),
              style: const TextStyle(
                color: AppTheme.oceanBlue,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        backgroundColor: AppTheme.navy,
        elevation: 0,
        titleSpacing: 12,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(50),
              child: Image.asset(
                'assets/images/austin_aquatic_logo.png',
                width: 42,
                height: 42,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppTheme.cardColor,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: const Icon(Icons.water, color: AppTheme.oceanBlue),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AUSTIN AQUATIC',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Business Dashboard',
                  style: TextStyle(fontSize: 11, color: AppTheme.secondaryText),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh dashboard',
            onPressed: _loadDashboard,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
        child: _loading
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 220),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 25),
                children: [
                  Text(
                    'Hello, $_name 👋',
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Here is your aquarium shop overview.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.purple.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _role.toUpperCase(),
                        style: const TextStyle(
                          color: AppTheme.oceanBlue,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    "Today's Overview",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 15),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.35,
                    children: [
                      _SummaryCard(
                        title: "Today's Sales",
                        value: _money(_todaySales),
                        icon: Icons.point_of_sale_rounded,
                        color: AppTheme.oceanBlue,
                      ),
                      _SummaryCard(
                        title: "Today's Expenses",
                        value: _money(_todayExpenses),
                        icon: Icons.account_balance_wallet_outlined,
                        color: AppTheme.orange,
                      ),
                      _SummaryCard(
                        title: "Today's Profit",
                        value: _money(_todayProfit),
                        icon: Icons.trending_up_rounded,
                        color: const Color(0xFF4ADE80),
                      ),
                      _SummaryCard(
                        title: 'Total Products',
                        value: _totalProducts.toString(),
                        icon: Icons.inventory_2_outlined,
                        color: const Color(0xFFB794F4),
                      ),
                    ],
                  ),
                  if (_loadError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Some dashboard data could not be loaded. Pull down to retry.',
                      style: TextStyle(
                        color: Colors.orange.shade200,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  const Text(
                    'Quick Actions',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 15),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.65,
                    children: [
                      _QuickActionCard(
                        title: 'New Sale',
                        subtitle: 'Record a sale',
                        icon: Icons.shopping_cart_outlined,
                        onTap: () => _openSales(context),
                      ),
                      _QuickActionCard(
                        title: 'Inventory',
                        subtitle: 'Manage stock',
                        icon: Icons.inventory_2_outlined,
                        onTap: () => _openInventory(context),
                      ),
                      _QuickActionCard(
                        title: 'Purchase',
                        subtitle: 'Manage purchases',
                        icon: Icons.local_shipping_outlined,
                        onTap: () => _openPurchases(context),
                      ),
                      _QuickActionCard(
                        title: 'Suppliers',
                        subtitle: 'Manage suppliers',
                        icon: Icons.people_outline,
                        onTap: () => _openSuppliers(context),
                      ),
                      _QuickActionCard(
                        title: 'Expenses',
                        subtitle: 'Track expenses',
                        icon: Icons.receipt_long_outlined,
                        onTap: () => _openExpenses(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Recent Sales',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildRecentSales(),
                ],
              ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppTheme.cardColor,
        indicatorColor: AppTheme.purple,
        selectedIndex: 0,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              _loadDashboard();
              break;
            case 1:
              _openInventory(context);
              break;
            case 2:
              _openSales(context);
              break;
            case 3:
              _showMoreOptions(context);
              break;
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Stock',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            label: 'Sales',
          ),
          NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'More'),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 23),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.secondaryText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.purple.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Icon(icon, color: AppTheme.oceanBlue, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.secondaryText,
                        fontSize: 10,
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
  }
}
