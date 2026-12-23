import 'package:material_ui/material_ui.dart';

import '../../services/supabase_config.dart';
import '../../theme/app_theme.dart';
import 'add_sale_screen.dart';
import 'sale_details_screen.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _client = SupabaseConfig.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _sales = [];
  bool _isLoading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSales() async {
    if (mounted) setState(() => _isLoading = true);

    try {
      final response = await _client
          .from('sales')
          .select()
          .order('sale_date', ascending: false);

      if (!mounted) return;

      setState(() {
        _sales = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Unable to load sales: $e', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  double _number(dynamic value) {
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _money(dynamic value) {
    return '₹${_number(value).toStringAsFixed(2)}';
  }

  String _formatDate(dynamic value) {
    if (value == null) return '-';

    final date = DateTime.tryParse(value.toString())?.toLocal();
    if (date == null) return '-';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  List<Map<String, dynamic>> get _filteredSales {
    if (_search.trim().isEmpty) return _sales;

    final query = _search.toLowerCase().trim();

    return _sales.where((sale) {
      final customer = (sale['customer_name'] ?? '').toString().toLowerCase();
      final id = (sale['id'] ?? '').toString().toLowerCase();

      return customer.contains(query) || id.contains(query);
    }).toList();
  }

  double get _totalSales {
    return _sales.fold(0, (sum, sale) => sum + _number(sale['total_amount']));
  }

  Future<void> _openAddSale() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddSaleScreen()),
    );

    if (result == true) {
      _loadSales();
    }
  }

  Future<void> _openDetails(Map<String, dynamic> sale) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SaleDetailsScreen(saleId: sale['id'].toString()),
      ),
    );

    if (result == true) {
      _loadSales();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredSales;

    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        title: const Text(
          'Sales',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(onPressed: _loadSales, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSale,
        backgroundColor: AppTheme.oceanBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Sale'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadSales,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.purple, AppTheme.oceanBlue],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Sales',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _money(_totalSales),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_sales.length} transactions',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() => _search = value);
              },
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search customer or sale ID',
                hintStyle: TextStyle(color: AppTheme.secondaryText),
                prefixIcon: const Icon(Icons.search, color: AppTheme.oceanBlue),
                suffixIcon: _search.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _search = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: AppTheme.cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Sales History',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  color: AppTheme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      color: AppTheme.secondaryText,
                      size: 45,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _search.isEmpty
                          ? 'No sales recorded yet'
                          : 'No matching sales found',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    if (_search.isEmpty) ...[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _openAddSale,
                        icon: const Icon(Icons.add),
                        label: const Text('Create First Sale'),
                      ),
                    ],
                  ],
                ),
              )
            else
              ...filtered.map((sale) {
                final customer = (sale['customer_name'] ?? '')
                    .toString()
                    .trim();
                final cash = _number(sale['cash_amount']);
                final upi = _number(sale['upi_amount']);

                return Card(
                  color: AppTheme.cardColor,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),
                    onTap: () => _openDetails(sale),
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.oceanBlue.withValues(
                        alpha: 0.15,
                      ),
                      child: const Icon(
                        Icons.receipt_long,
                        color: AppTheme.oceanBlue,
                      ),
                    ),
                    title: Text(
                      customer.isEmpty ? 'Walk-in Customer' : customer,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _formatDate(sale['sale_date']),
                            style: const TextStyle(
                              color: AppTheme.secondaryText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Cash: ${_money(cash)}  •  UPI: ${_money(upi)}',
                            style: const TextStyle(
                              color: AppTheme.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _money(sale['total_amount']),
                          style: const TextStyle(
                            color: AppTheme.oceanBlue,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 13,
                          color: Colors.white54,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 75),
          ],
        ),
      ),
    );
  }
}
