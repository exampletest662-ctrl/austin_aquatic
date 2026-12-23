import 'package:material_ui/material_ui.dart';

import '../../services/supabase_config.dart';
import '../../theme/app_theme.dart';

class AddPurchaseScreen extends StatefulWidget {
  const AddPurchaseScreen({super.key});

  @override
  State<AddPurchaseScreen> createState() => _AddPurchaseScreenState();
}

class _PurchaseLine {
  String? productId;
  String unit = 'piece';

  final quantity = TextEditingController(text: '1');
  final cost = TextEditingController(text: '0');

  double get total =>
      (double.tryParse(quantity.text) ?? 0) * (double.tryParse(cost.text) ?? 0);

  void dispose() {
    quantity.dispose();
    cost.dispose();
  }
}

class _AddPurchaseScreenState extends State<AddPurchaseScreen> {
  final _client = SupabaseConfig.client;
  final _formKey = GlobalKey<FormState>();

  final _invoiceController = TextEditingController();
  final _notesController = TextEditingController();

  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _suppliers = [];

  final List<_PurchaseLine> _lines = [];

  String? _supplierId;
  DateTime _purchaseDate = DateTime.now();

  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    try {
      final results = await Future.wait([
        _client
            .from('products')
            .select('id,name,unit')
            .eq('is_active', true)
            .order('name'),
        _client
            .from('suppliers')
            .select('id,name')
            .eq('is_active', true)
            .order('name'),
      ]);

      if (!mounted) return;

      setState(() {
        _products = List<Map<String, dynamic>>.from(results[0]);

        _suppliers = List<Map<String, dynamic>>.from(results[1]);

        _lines.add(_PurchaseLine());
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Unable to load options: $e');
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  double get _grandTotal {
    return _lines.fold(0.0, (sum, line) => sum + line.total);
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppTheme.secondaryText),
      filled: true,
      fillColor: AppTheme.cardColor,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  void _addLine() {
    setState(() {
      _lines.add(_PurchaseLine());
    });
  }

  void _removeLine(int index) {
    if (_lines.length == 1) return;

    setState(() {
      _lines[index].dispose();
      _lines.removeAt(index);
    });
  }

  Future<void> _savePurchase() async {
    if (!_formKey.currentState!.validate()) return;

    if (_lines.any((line) => line.productId == null)) {
      _message('Please select all products.');
      return;
    }

    setState(() => _saving = true);

    try {
      final items = _lines.map((line) {
        return {
          'product_id': line.productId,
          'quantity': double.parse(line.quantity.text.trim()),
          'unit_cost': double.parse(line.cost.text.trim()),
        };
      }).toList();

      await _client.rpc(
        'create_purchase',
        params: {
          'p_supplier_id': _supplierId,
          'p_invoice_number': _invoiceController.text.trim().isEmpty
              ? null
              : _invoiceController.text.trim(),
          'p_purchase_date': _purchaseDate.toIso8601String().substring(0, 10),
          'p_notes': _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          'p_items': items,
        },
      );

      if (!mounted) return;

      _message('Purchase saved successfully.');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _message('Unable to save purchase: $e');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    _invoiceController.dispose();
    _notesController.dispose();

    for (final line in _lines) {
      line.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        title: const Text('Add Purchase'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  DropdownButtonFormField<String?>(
                    initialValue: _supplierId,
                    dropdownColor: AppTheme.cardColor,
                    decoration: _decoration('Supplier (optional)'),
                    style: const TextStyle(color: Colors.white),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No supplier'),
                      ),
                      ..._suppliers.map((supplier) {
                        return DropdownMenuItem<String?>(
                          value: supplier['id'].toString(),
                          child: Text(supplier['name'].toString()),
                        );
                      }),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _supplierId = value;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _invoiceController,
                    style: const TextStyle(color: Colors.white),
                    decoration: _decoration('Invoice number (optional)'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _purchaseDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );

                      if (picked != null) {
                        setState(() {
                          _purchaseDate = picked;
                        });
                      }
                    },
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      'Purchase date: '
                      '${_purchaseDate.toIso8601String().substring(0, 10)}',
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Purchase Items',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _addLine,
                        icon: const Icon(Icons.add),
                        label: const Text('Add Item'),
                      ),
                    ],
                  ),
                  ...List.generate(_lines.length, (index) {
                    final line = _lines[index];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: AppTheme.cardColor,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: line.productId,
                                  isExpanded: true,
                                  dropdownColor: AppTheme.cardColor,
                                  decoration: _decoration('Product'),
                                  style: const TextStyle(color: Colors.white),
                                  items: _products.map((product) {
                                    return DropdownMenuItem<String>(
                                      value: product['id'].toString(),
                                      child: Text(
                                        product['name'].toString(),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      line.productId = value;

                                      final product = _products.firstWhere(
                                        (p) => p['id'].toString() == value,
                                      );

                                      line.unit = (product['unit'] ?? 'piece')
                                          .toString();
                                    });
                                  },
                                  validator: (value) =>
                                      value == null ? 'Select product' : null,
                                ),
                              ),
                              IconButton(
                                onPressed: () => _removeLine(index),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.redAccent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: line.quantity,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _decoration(
                                    'Quantity (${line.unit})',
                                  ),
                                  validator: (value) {
                                    final number = double.tryParse(value ?? '');

                                    if (number == null || number <= 0) {
                                      return 'Enter valid quantity';
                                    }

                                    return null;
                                  },
                                  onChanged: (_) {
                                    setState(() {});
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: line.cost,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _decoration('Unit cost ₹'),
                                  validator: (value) {
                                    final number = double.tryParse(value ?? '');

                                    if (number == null || number < 0) {
                                      return 'Enter valid cost';
                                    }

                                    return null;
                                  },
                                  onChanged: (_) {
                                    setState(() {});
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              'Line total: '
                              '₹${line.total.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: AppTheme.oceanBlue,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  TextFormField(
                    controller: _notesController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white),
                    decoration: _decoration('Notes'),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.purple,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Grand Total',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '₹${_grandTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _saving ? null : _savePurchase,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.oceanBlue,
                      foregroundColor: AppTheme.navy,
                    ),
                    child: _saving
                        ? const CircularProgressIndicator()
                        : const Text('Save Purchase'),
                  ),
                  const SizedBox(height: 25),
                ],
              ),
            ),
    );
  }
}
