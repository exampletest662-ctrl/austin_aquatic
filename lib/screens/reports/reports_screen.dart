import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/app_theme.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  String _selectedPeriod = 'Today';
  DateTimeRange? _customRange;

  bool _loading = true;
  String? _error;

  double _totalSales = 0;
  double _cashSales = 0;
  double _upiSales = 0;
  double _grossProfit = 0;

  double _totalExpenses = 0;
  double _cashExpenses = 0;
  double _upiExpenses = 0;

  double _totalPurchases = 0;
  double _netProfit = 0;

  int _totalTransactions = 0;

  List<Map<String, dynamic>> _topProducts = [];
  List<Map<String, dynamic>> _lowStockProducts = [];

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  DateTimeRange _getDateRange() {
    final now = DateTime.now();

    switch (_selectedPeriod) {
      case 'Yesterday':
        final yesterday = DateTime(now.year, now.month, now.day - 1);
        return DateTimeRange(start: yesterday, end: yesterday);

      case 'Last 7 days':
        final today = DateTime(now.year, now.month, now.day);
        return DateTimeRange(
          start: today.subtract(const Duration(days: 6)),
          end: today,
        );

      case 'This month':
        final firstDay = DateTime(now.year, now.month, 1);
        final today = DateTime(now.year, now.month, now.day);
        return DateTimeRange(start: firstDay, end: today);

      case 'Last month':
        final firstDay = DateTime(now.year, now.month - 1, 1);
        final lastDay = DateTime(now.year, now.month, 0);
        return DateTimeRange(start: firstDay, end: lastDay);

      case 'Custom':
        return _customRange ??
            DateTimeRange(
              start: DateTime(now.year, now.month, now.day),
              end: DateTime(now.year, now.month, now.day),
            );

      case 'Today':
      default:
        final today = DateTime(now.year, now.month, now.day);
        return DateTimeRange(start: today, end: today);
    }
  }

  String _dateString(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  double _number(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  Future<void> _loadReports() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final range = _getDateRange();

      final startDate = DateTime(
        range.start.year,
        range.start.month,
        range.start.day,
      );

      final endDate = DateTime(range.end.year, range.end.month, range.end.day);

      final startTimestamp = startDate.toUtc().toIso8601String();
      final endTimestamp = endDate
          .add(const Duration(days: 1))
          .toUtc()
          .toIso8601String();

      final startString = _dateString(startDate);
      final endString = _dateString(endDate);

      // 1. Sales
      final salesResponse = await _supabase
          .from('sales')
          .select()
          .eq('status', 'completed')
          .gte('sale_date', startTimestamp)
          .lt('sale_date', endTimestamp)
          .order('sale_date', ascending: false);

      final sales = List<Map<String, dynamic>>.from(salesResponse);

      double salesTotal = 0;
      double cashTotal = 0;
      double upiTotal = 0;

      for (final sale in sales) {
        salesTotal += _number(sale['total_amount']);
        cashTotal += _number(sale['cash_amount']);
        upiTotal += _number(sale['upi_amount']);
      }

      // 2. Sale items - historical cost and selling-price snapshots
      double calculatedGrossProfit = 0;
      final Map<String, Map<String, dynamic>> productSummary = {};

      if (sales.isNotEmpty) {
        final saleIds = sales
            .map((sale) => sale['id'])
            .where((id) => id != null)
            .toList();

        if (saleIds.isNotEmpty) {
          final itemsResponse = await _supabase
              .from('sale_items')
              .select()
              .inFilter('sale_id', saleIds);

          final items = List<Map<String, dynamic>>.from(itemsResponse);

          for (final item in items) {
            final quantity = _number(item['quantity']);
            final lineTotal = _number(item['line_total']);
            final lineCost = _number(item['line_cost']);

            calculatedGrossProfit += lineTotal - lineCost;

            final productId =
                item['product_id']?.toString() ??
                item['product_name']?.toString() ??
                'unknown';

            final productName =
                item['product_name']?.toString() ?? 'Unknown product';

            if (!productSummary.containsKey(productId)) {
              productSummary[productId] = {
                'name': productName,
                'quantity': 0.0,
                'sales': 0.0,
                'profit': 0.0,
              };
            }

            productSummary[productId]!['quantity'] =
                _number(productSummary[productId]!['quantity']) + quantity;

            productSummary[productId]!['sales'] =
                _number(productSummary[productId]!['sales']) + lineTotal;

            productSummary[productId]!['profit'] =
                _number(productSummary[productId]!['profit']) +
                lineTotal -
                lineCost;
          }
        }
      }

      // 3. Expenses
      final expensesResponse = await _supabase
          .from('expenses')
          .select()
          .gte('expense_date', startString)
          .lte('expense_date', endString)
          .order('expense_date', ascending: false);

      final expenses = List<Map<String, dynamic>>.from(expensesResponse);

      double expensesTotal = 0;
      double expensesCash = 0;
      double expensesUpi = 0;

      for (final expense in expenses) {
        final amount = _number(expense['amount']);
        expensesTotal += amount;

        if (expense['payment_method'] == 'cash') {
          expensesCash += amount;
        } else if (expense['payment_method'] == 'upi') {
          expensesUpi += amount;
        }
      }

      // 4. Purchases - displayed separately
      final purchasesResponse = await _supabase
          .from('purchases')
          .select('total_amount, status')
          .eq('status', 'received')
          .gte('purchase_date', startString)
          .lte('purchase_date', endString);

      final purchases = List<Map<String, dynamic>>.from(purchasesResponse);

      double purchasesTotal = 0;

      for (final purchase in purchases) {
        purchasesTotal += _number(purchase['total_amount']);
      }

      // 5. Low-stock products
      final productsResponse = await _supabase
          .from('products')
          .select(
            'id, name, unit, stock_quantity, low_stock_threshold, '
            'track_stock, is_active',
          )
          .eq('is_active', true)
          .eq('track_stock', true)
          .order('name');

      final products = List<Map<String, dynamic>>.from(productsResponse);

      final lowStock = products.where((product) {
        final stock = _number(product['stock_quantity']);
        final threshold = _number(product['low_stock_threshold']);
        return stock <= threshold;
      }).toList();

      // 6. Best-selling products
      final topProducts = productSummary.values.toList();

      topProducts.sort(
        (a, b) => _number(b['quantity']).compareTo(_number(a['quantity'])),
      );

      final netProfit = calculatedGrossProfit - expensesTotal;

      if (!mounted) return;

      setState(() {
        _totalSales = salesTotal;
        _cashSales = cashTotal;
        _upiSales = upiTotal;
        _grossProfit = calculatedGrossProfit;

        _totalExpenses = expensesTotal;
        _cashExpenses = expensesCash;
        _upiExpenses = expensesUpi;

        _totalPurchases = purchasesTotal;
        _netProfit = netProfit;

        _totalTransactions = sales.length;

        _topProducts = topProducts.take(5).toList();
        _lowStockProducts = lowStock;

        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _selectCustomRange() async {
    final now = DateTime.now();

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _customRange ?? _getDateRange(),
      helpText: 'Select report date range',
    );

    if (picked == null) return;

    setState(() {
      _selectedPeriod = 'Custom';
      _customRange = picked;
    });

    await _loadReports();
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _formatMoney(double amount) {
    return '₹${amount.toStringAsFixed(2)}';
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: AppTheme.secondaryText, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _summaryCard({
    required String title,
    required double amount,
    required IconData icon,
    required Color color,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  title,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatMoney(amount),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppTheme.secondaryText,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _paymentRow({
    required String title,
    required double cash,
    required double upi,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _paymentAmount('Cash', cash, Icons.money, color)),
              const SizedBox(width: 12),
              Expanded(
                child: _paymentAmount(
                  'UPI',
                  upi,
                  Icons.qr_code,
                  AppTheme.oceanBlue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _paymentAmount(
    String title,
    double amount,
    IconData icon,
    Color color,
  ) {
    return Row(
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.secondaryText,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  _formatMoney(amount),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _productTile(Map<String, dynamic> product, int index) {
    final quantity = _number(product['quantity']);
    final sales = _number(product['sales']);

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.oceanBlue.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: AppTheme.oceanBlue,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product['name']?.toString() ?? 'Unknown product',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${quantity.toStringAsFixed(2)} sold',
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            _formatMoney(sales),
            style: const TextStyle(
              color: AppTheme.oceanBlue,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _lowStockTile(Map<String, dynamic> product) {
    final stock = _number(product['stock_quantity']);
    final threshold = _number(product['low_stock_threshold']);
    final unit = product['unit']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(top: 9),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppTheme.orange,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product['name']?.toString() ?? 'Unknown product',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Minimum: ${threshold.toStringAsFixed(2)} $unit',
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${stock.toStringAsFixed(2)} $unit',
            style: const TextStyle(
              color: AppTheme.orange,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyMessage(String message) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppTheme.secondaryText, fontSize: 13),
      ),
    );
  }

  Widget _buildReportContent() {
    final range = _getDateRange();

    return RefreshIndicator(
      onRefresh: _loadReports,
      color: AppTheme.oceanBlue,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
        children: [
          // Date filter
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.cardColor,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Report Period',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      [
                        'Today',
                        'Yesterday',
                        'Last 7 days',
                        'This month',
                        'Last month',
                      ].map((period) {
                        final selected = _selectedPeriod == period;

                        return ChoiceChip(
                          label: Text(period),
                          selected: selected,
                          onSelected: (_) {
                            setState(() {
                              _selectedPeriod = period;
                              _customRange = null;
                            });
                            _loadReports();
                          },
                          selectedColor: AppTheme.oceanBlue,
                          backgroundColor: AppTheme.navy,
                          labelStyle: TextStyle(
                            color: selected
                                ? Colors.white
                                : AppTheme.secondaryText,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          side: BorderSide.none,
                        );
                      }).toList(),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _selectCustomRange,
                  icon: const Icon(Icons.calendar_month, size: 17),
                  label: Text(
                    _selectedPeriod == 'Custom' && _customRange != null
                        ? '${_formatDate(_customRange!.start)} - '
                              '${_formatDate(_customRange!.end)}'
                        : 'Custom date range',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.oceanBlue,
                    side: const BorderSide(color: AppTheme.oceanBlue),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${_formatDate(range.start)} - ${_formatDate(range.end)}',
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          _sectionTitle(
            'Business Overview',
            subtitle: 'Financial summary for the selected period',
          ),
          const SizedBox(height: 12),

          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = (constraints.maxWidth - 12) / 2;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: cardWidth,
                    child: _summaryCard(
                      title: 'Total Sales',
                      amount: _totalSales,
                      icon: Icons.point_of_sale,
                      color: AppTheme.oceanBlue,
                      subtitle: '$_totalTransactions transactions',
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _summaryCard(
                      title: 'Gross Profit',
                      amount: _grossProfit,
                      icon: Icons.trending_up,
                      color: Colors.greenAccent,
                      subtitle: 'Before expenses',
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _summaryCard(
                      title: 'Expenses',
                      amount: _totalExpenses,
                      icon: Icons.receipt_long,
                      color: AppTheme.orange,
                      subtitle: 'Operating expenses',
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _summaryCard(
                      title: 'Net Profit',
                      amount: _netProfit,
                      icon: Icons.account_balance_wallet,
                      color: _netProfit >= 0
                          ? Colors.greenAccent
                          : Colors.redAccent,
                      subtitle: 'Gross profit - expenses',
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 24),

          _sectionTitle(
            'Payment Summary',
            subtitle: 'Cash and UPI collection and spending',
          ),
          const SizedBox(height: 12),

          _paymentRow(
            title: 'Sales Collection',
            cash: _cashSales,
            upi: _upiSales,
            color: Colors.greenAccent,
          ),

          const SizedBox(height: 10),

          _paymentRow(
            title: 'Expense Payments',
            cash: _cashExpenses,
            upi: _upiExpenses,
            color: AppTheme.orange,
          ),

          const SizedBox(height: 24),

          _sectionTitle(
            'Purchase Summary',
            subtitle: 'Received stock purchases during this period',
          ),
          const SizedBox(height: 12),

          _summaryCard(
            title: 'Total Purchases',
            amount: _totalPurchases,
            icon: Icons.shopping_cart_outlined,
            color: AppTheme.orange,
            subtitle: 'Separate from operating expenses',
          ),

          const SizedBox(height: 24),

          _sectionTitle(
            'Best-Selling Products',
            subtitle: 'Top 5 products by quantity sold',
          ),

          if (_topProducts.isEmpty)
            _emptyMessage('No product sales found for this period.')
          else
            ..._topProducts.asMap().entries.map(
              (entry) => _productTile(entry.value, entry.key),
            ),

          const SizedBox(height: 24),

          _sectionTitle(
            'Low Stock Products',
            subtitle: 'Products at or below their minimum stock level',
          ),

          if (_lowStockProducts.isEmpty)
            _emptyMessage('No low-stock products. Stock levels look good.')
          else
            ..._lowStockProducts.map(_lowStockTile),

          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.cardColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: AppTheme.oceanBlue, size: 19),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Gross profit uses the saved selling price and '
                    'purchase cost of each sale item. Net profit is '
                    'gross profit minus recorded expenses. Purchases '
                    'are shown separately and are not deducted twice.',
                    style: TextStyle(
                      color: AppTheme.secondaryText,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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
        title: const Text(
          'Reports',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _loadReports,
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh reports',
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.oceanBlue),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.redAccent,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Unable to load reports',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _loadReports,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : _buildReportContent(),
    );
  }
}
