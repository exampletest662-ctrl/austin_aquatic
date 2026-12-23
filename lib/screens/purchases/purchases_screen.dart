import 'package:material_ui/material_ui.dart';

import '../../services/supabase_config.dart';
import '../../theme/app_theme.dart';
import 'add_purchase_screen.dart';
import 'purchase_details_screen.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final _client = SupabaseConfig.client;

  List<Map<String, dynamic>> _purchases = [];
  bool _loading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadPurchases();
  }

  Future<void> _loadPurchases() async {
    try {
      final data = await _client
          .from('purchases')
          .select('*, suppliers(name)')
          .order('purchase_date', ascending: false);

      if (!mounted) return;

      setState(() {
        _purchases = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Unable to load purchases: $e');
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _money(dynamic value) {
    final amount = (value as num?)?.toDouble() ?? 0;
    return '₹${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _purchases.where((p) {
      final invoice = (p['invoice_number'] ?? '').toString().toLowerCase();
      final supplier = (p['suppliers']?['name'] ?? '').toString().toLowerCase();

      return invoice.contains(_search) || supplier.contains(_search);
    }).toList();

    final total = filtered.fold<double>(
      0,
      (sum, p) => sum + ((p['total_amount'] as num?)?.toDouble() ?? 0),
    );

    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        title: const Text('Purchases'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _loadPurchases,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.oceanBlue,
        foregroundColor: AppTheme.navy,
        icon: const Icon(Icons.add),
        label: const Text('Add Purchase'),
        onPressed: () async {
          final result = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => const AddPurchaseScreen()),
          );

          if (result == true) {
            _loadPurchases();
          }
        },
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPurchases,
              child: ListView(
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
                        const Text(
                          'Total Purchase Value',
                          style: TextStyle(color: AppTheme.secondaryText),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _money(total),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 25,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${filtered.length} purchase records',
                          style: const TextStyle(color: AppTheme.secondaryText),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    style: const TextStyle(color: Colors.white),
                    onChanged: (value) {
                      setState(() {
                        _search = value.toLowerCase();
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search invoice or supplier',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: AppTheme.cardColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (filtered.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(30),
                        child: Text(
                          'No purchases found',
                          style: TextStyle(color: AppTheme.secondaryText),
                        ),
                      ),
                    ),
                  ...filtered.map((purchase) {
                    final supplier =
                        purchase['suppliers']?['name'] ?? 'No supplier';

                    return Card(
                      color: AppTheme.cardColor,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(14),
                        title: Text(
                          purchase['invoice_number'] ?? 'Purchase',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '$supplier\n${purchase['purchase_date']}',
                            style: const TextStyle(
                              color: AppTheme.secondaryText,
                              height: 1.5,
                            ),
                          ),
                        ),
                        trailing: Text(
                          _money(purchase['total_amount']),
                          style: const TextStyle(
                            color: AppTheme.oceanBlue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PurchaseDetailsScreen(
                                purchaseId: purchase['id'].toString(),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  }),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }
}
