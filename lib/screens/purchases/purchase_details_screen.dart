import 'package:material_ui/material_ui.dart';

import '../../services/supabase_config.dart';
import '../../theme/app_theme.dart';

class PurchaseDetailsScreen extends StatefulWidget {
  final String purchaseId;

  const PurchaseDetailsScreen({super.key, required this.purchaseId});

  @override
  State<PurchaseDetailsScreen> createState() => _PurchaseDetailsScreenState();
}

class _PurchaseDetailsScreenState extends State<PurchaseDetailsScreen> {
  final _client = SupabaseConfig.client;

  Map<String, dynamic>? _purchase;
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final purchase = await _client
          .from('purchases')
          .select('*, suppliers(name,phone,email,address)')
          .eq('id', widget.purchaseId)
          .single();

      final items = await _client
          .from('purchase_items')
          .select('*, products(name,unit)')
          .eq('purchase_id', widget.purchaseId);

      if (!mounted) return;

      setState(() {
        _purchase = Map<String, dynamic>.from(purchase);
        _items = List<Map<String, dynamic>>.from(items);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to load purchase: $e')));
    }
  }

  String _money(dynamic value) {
    final amount = (value as num?)?.toDouble() ?? 0;
    return '₹${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final purchase = _purchase;

    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        title: const Text('Purchase Details'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : purchase == null
          ? const Center(
              child: Text(
                'Purchase not found',
                style: TextStyle(color: Colors.white),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.purple, AppTheme.cardColor],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        purchase['invoice_number'] ?? 'Purchase',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Date: ${purchase['purchase_date']}',
                        style: const TextStyle(color: AppTheme.secondaryText),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Supplier: '
                        '${purchase['suppliers']?['name'] ?? 'Not specified'}',
                        style: const TextStyle(color: AppTheme.secondaryText),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _money(purchase['total_amount']),
                        style: const TextStyle(
                          color: AppTheme.oceanBlue,
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Purchase Items',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                ..._items.map((item) {
                  final product = item['products'];

                  return Card(
                    color: AppTheme.cardColor,
                    child: ListTile(
                      title: Text(
                        product?['name']?.toString() ?? 'Product',
                        style: const TextStyle(color: Colors.white),
                      ),
                      subtitle: Text(
                        '${item['quantity']} '
                        '${product?['unit'] ?? ''} × '
                        '${_money(item['unit_cost'])}',
                        style: const TextStyle(color: AppTheme.secondaryText),
                      ),
                      trailing: Text(
                        _money(item['line_total']),
                        style: const TextStyle(
                          color: AppTheme.oceanBlue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                }),
                if ((purchase['notes'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Notes',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    purchase['notes'].toString(),
                    style: const TextStyle(color: AppTheme.secondaryText),
                  ),
                ],
              ],
            ),
    );
  }
}
