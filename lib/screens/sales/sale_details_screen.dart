import 'package:material_ui/material_ui.dart';

import '../../services/supabase_config.dart';
import '../../theme/app_theme.dart';

class SaleDetailsScreen extends StatefulWidget {
  final String saleId;

  const SaleDetailsScreen({super.key, required this.saleId});

  @override
  State<SaleDetailsScreen> createState() => _SaleDetailsScreenState();
}

class _SaleDetailsScreenState extends State<SaleDetailsScreen> {
  final _client = SupabaseConfig.client;

  Map<String, dynamic>? _sale;
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDetails();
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

  Future<void> _loadDetails() async {
    setState(() => _isLoading = true);

    try {
      final saleResponse = await _client
          .from('sales')
          .select()
          .eq('id', widget.saleId)
          .single();

      final itemsResponse = await _client
          .from('sale_items')
          .select()
          .eq('sale_id', widget.saleId)
          .order('created_at');

      if (!mounted) return;

      setState(() {
        _sale = Map<String, dynamic>.from(saleResponse);
        _items = List<Map<String, dynamic>>.from(itemsResponse);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load sale details: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppTheme.oceanBlue),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(
    String label,
    String value, {
    Color valueColor = Colors.white,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.secondaryText,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: valueColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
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
        title: const Text('Sale Details'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(onPressed: _loadDetails, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _sale == null
          ? const Center(
              child: Text(
                'Sale not found',
                style: TextStyle(color: Colors.white70),
              ),
            )
          : _buildContent(),
    );
  }

  Widget _buildContent() {
    final sale = _sale!;
    final customer = (sale['customer_name'] ?? '').toString().trim();
    final cash = _number(sale['cash_amount']);
    final upi = _number(sale['upi_amount']);
    final total = _number(sale['total_amount']);
    final status = (sale['status'] ?? 'completed').toString();

    final totalCost = _items.fold<double>(
      0,
      (sum, item) => sum + _number(item['line_cost']),
    );

    final profit = total - totalCost;

    return RefreshIndicator(
      onRefresh: _loadDetails,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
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
                  'Sale Total',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Text(
                  _money(total),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          _sectionCard(
            title: 'Sale Information',
            icon: Icons.receipt_long_outlined,
            child: Column(
              children: [
                _infoRow(
                  'Customer',
                  customer.isEmpty ? 'Walk-in Customer' : customer,
                ),
                _infoRow('Sale ID', widget.saleId),
                _infoRow('Date', _formatDate(sale['sale_date'])),
                _infoRow('Status', status.toUpperCase()),
                if ((sale['notes'] ?? '').toString().trim().isNotEmpty)
                  _infoRow('Notes', sale['notes'].toString()),
              ],
            ),
          ),

          const SizedBox(height: 16),

          _sectionCard(
            title: 'Products Sold',
            icon: Icons.shopping_bag_outlined,
            child: _items.isEmpty
                ? const Text(
                    'No sale items found',
                    style: TextStyle(color: Colors.white70),
                  )
                : Column(
                    children: [
                      ..._items.map((item) {
                        final name = (item['product_name'] ?? 'Product')
                            .toString();
                        final unit = (item['unit'] ?? '').toString();
                        final quantity = _number(item['quantity']);
                        final price = _number(item['unit_price']);
                        final lineTotal = _number(item['line_total']);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.only(bottom: 12),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Colors.white12),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _money(lineTotal),
                                    style: const TextStyle(
                                      color: AppTheme.oceanBlue,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${quantity.toString()} $unit × ${_money(price)}',
                                style: const TextStyle(
                                  color: AppTheme.secondaryText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      _infoRow('Total items', '${_items.length}'),
                      _infoRow(
                        'Total quantity',
                        _items
                            .fold<double>(
                              0,
                              (sum, item) => sum + _number(item['quantity']),
                            )
                            .toString(),
                      ),
                    ],
                  ),
          ),

          const SizedBox(height: 16),

          _sectionCard(
            title: 'Payment Breakdown',
            icon: Icons.payments_outlined,
            child: Column(
              children: [
                _infoRow(
                  'Cash received',
                  _money(cash),
                  valueColor: Colors.greenAccent,
                ),
                _infoRow(
                  'UPI received',
                  _money(upi),
                  valueColor: AppTheme.oceanBlue,
                ),
                const Divider(color: Colors.white24),
                _infoRow(
                  'Total received',
                  _money(cash + upi),
                  valueColor: Colors.white,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          _sectionCard(
            title: 'Sale Profit Summary',
            icon: Icons.trending_up,
            child: Column(
              children: [
                _infoRow('Sale amount', _money(total)),
                _infoRow('Recorded product cost', _money(totalCost)),
                const Divider(color: Colors.white24),
                _infoRow(
                  'Gross profit',
                  _money(profit),
                  valueColor: profit >= 0
                      ? Colors.greenAccent
                      : Colors.redAccent,
                ),
                const Text(
                  'Gross profit is calculated from the product costs '
                  'saved when this sale was created. It does not include '
                  'operating expenses.',
                  style: TextStyle(color: AppTheme.secondaryText, fontSize: 11),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),
        ],
      ),
    );
  }
}
