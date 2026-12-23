import 'package:material_ui/material_ui.dart';

import '../../services/supabase_config.dart';
import '../../theme/app_theme.dart';
import 'supplier_form_screen.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final _client = SupabaseConfig.client;

  List<Map<String, dynamic>> _suppliers = [];
  bool _loading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    try {
      final data = await _client
          .from('suppliers')
          .select()
          .eq('is_active', true)
          .order('name');

      if (!mounted) return;

      setState(() {
        _suppliers = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);
      _message('Unable to load suppliers: $e');
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm({Map<String, dynamic>? supplier}) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => SupplierFormScreen(supplier: supplier)),
    );

    if (result == true) {
      _loadSuppliers();
    }
  }

  Future<void> _deactivateSupplier(Map<String, dynamic> supplier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        title: const Text(
          'Deactivate Supplier',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to deactivate '
          '${supplier['name']}?',
          style: const TextStyle(color: AppTheme.secondaryText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _client
          .from('suppliers')
          .update({'is_active': false})
          .eq('id', supplier['id']);

      if (!mounted) return;

      _message('Supplier deactivated.');
      _loadSuppliers();
    } catch (e) {
      if (!mounted) return;
      _message('Unable to deactivate supplier: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _suppliers.where((supplier) {
      final name = (supplier['name'] ?? '').toString().toLowerCase();
      final phone = (supplier['phone'] ?? '').toString().toLowerCase();

      return name.contains(_search) || phone.contains(_search);
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        title: const Text('Suppliers'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _loadSuppliers,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: AppTheme.oceanBlue,
        foregroundColor: AppTheme.navy,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Supplier'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadSuppliers,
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
                    child: Row(
                      children: [
                        const Icon(
                          Icons.local_shipping_outlined,
                          color: AppTheme.oceanBlue,
                          size: 35,
                        ),
                        const SizedBox(width: 15),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Active Suppliers',
                              style: TextStyle(color: AppTheme.secondaryText),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${_suppliers.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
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
                      hintText: 'Search supplier or phone',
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
                    const Padding(
                      padding: EdgeInsets.all(30),
                      child: Center(
                        child: Text(
                          'No suppliers found',
                          style: TextStyle(color: AppTheme.secondaryText),
                        ),
                      ),
                    ),
                  ...filtered.map((supplier) {
                    return Card(
                      color: AppTheme.cardColor,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.purple,
                          child: Text(
                            supplier['name']
                                .toString()
                                .substring(0, 1)
                                .toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          supplier['name'].toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            [
                              if ((supplier['phone'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                supplier['phone'].toString(),
                              if ((supplier['email'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                supplier['email'].toString(),
                            ].join('\n'),
                            style: const TextStyle(
                              color: AppTheme.secondaryText,
                              height: 1.5,
                            ),
                          ),
                        ),
                        trailing: PopupMenuButton<String>(
                          icon: const Icon(
                            Icons.more_vert,
                            color: Colors.white,
                          ),
                          color: AppTheme.cardColor,
                          onSelected: (value) {
                            if (value == 'edit') {
                              _openForm(supplier: supplier);
                            } else if (value == 'deactivate') {
                              _deactivateSupplier(supplier);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text(
                                'Edit',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'deactivate',
                              child: Text(
                                'Deactivate',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ),
                          ],
                        ),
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
