import 'package:material_ui/material_ui.dart';

import '../../services/supabase_config.dart';
import '../../theme/app_theme.dart';

class AddSaleScreen extends StatefulWidget {
  const AddSaleScreen({super.key});

  @override
  State<AddSaleScreen> createState() => _AddSaleScreenState();
}

class _AddSaleScreenState extends State<AddSaleScreen> {
  final _client = SupabaseConfig.client;
  final _formKey = GlobalKey<FormState>();

  final _customerController = TextEditingController();
  final _notesController = TextEditingController();
  final _cashController = TextEditingController(text: '0');
  final _upiController = TextEditingController(text: '0');

  List<Map<String, dynamic>> _products = [];
  final Map<String, _CartItem> _cart = {};

  String? _selectedProductId;
  bool _isLoadingProducts = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _customerController.dispose();
    _notesController.dispose();
    _cashController.dispose();
    _upiController.dispose();

    for (final item in _cart.values) {
      item.quantityController.dispose();
    }

    super.dispose();
  }

  Future<void> _loadProducts() async {
    try {
      final response = await _client
          .from('products')
          .select(
            'id, name, unit, selling_price, stock_quantity, '
            'track_stock, is_active',
          )
          .eq('is_active', true)
          .order('name');

      if (!mounted) return;

      setState(() {
        _products = List<Map<String, dynamic>>.from(response);
        _isLoadingProducts = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingProducts = false);
      _showMessage('Unable to load products: $e', isError: true);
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

  String _money(double value) => '₹${value.toStringAsFixed(2)}';

  double get _totalAmount {
    return _cart.values.fold(
      0,
      (sum, item) => sum + (item.quantity * item.sellingPrice),
    );
  }

  double get _cashAmount => _number(_cashController.text);

  double get _upiAmount => _number(_upiController.text);

  double get _remainingPayment {
    return _totalAmount - _cashAmount - _upiAmount;
  }

  void _addProduct() {
    if (_selectedProductId == null) {
      _showMessage('Please select a product', isError: true);
      return;
    }

    final product = _products.firstWhere(
      (p) => p['id'].toString() == _selectedProductId,
    );

    final id = product['id'].toString();

    if (_cart.containsKey(id)) {
      _showMessage('Product is already added');
      return;
    }

    final price = _number(product['selling_price']);
    final stock = _number(product['stock_quantity']);
    final trackStock = product['track_stock'] == true;

    if (price < 0) {
      _showMessage('Invalid product selling price', isError: true);
      return;
    }

    if (trackStock && stock <= 0) {
      _showMessage('This product is out of stock', isError: true);
      return;
    }

    setState(() {
      _cart[id] = _CartItem(
        id: id,
        name: product['name'].toString(),
        unit: (product['unit'] ?? 'piece').toString(),
        sellingPrice: price,
        availableStock: stock,
        trackStock: trackStock,
      );

      _selectedProductId = null;
    });

    _showMessage('${product['name']} added');
  }

  void _changeQuantity(_CartItem item, double value) {
    if (value <= 0) {
      _showMessage('Quantity must be greater than zero', isError: true);
      return;
    }

    if (item.trackStock && value > item.availableStock) {
      _showMessage(
        'Only ${item.availableStock} ${item.unit} available',
        isError: true,
      );
      return;
    }

    setState(() {
      item.quantityController.text = _quantityText(value);
    });
  }

  String _quantityText(double value) {
    if (value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }
    return value.toString();
  }

  double _itemQuantity(_CartItem item) {
    return _number(item.quantityController.text);
  }

  void _removeProduct(String id) {
    setState(() {
      final item = _cart.remove(id);
      item?.quantityController.dispose();
    });
  }

  void _setFullCash() {
    setState(() {
      _cashController.text = _totalAmount.toStringAsFixed(2);
      _upiController.text = '0';
    });
  }

  void _setFullUpi() {
    setState(() {
      _cashController.text = '0';
      _upiController.text = _totalAmount.toStringAsFixed(2);
    });
  }

  void _setSplitPayment() {
    setState(() {
      final half = _totalAmount / 2;
      _cashController.text = half.toStringAsFixed(2);
      _upiController.text = (_totalAmount - half).toStringAsFixed(2);
    });
  }

  Future<void> _saveSale() async {
    if (!_formKey.currentState!.validate()) return;

    if (_cart.isEmpty) {
      _showMessage('Please add at least one product', isError: true);
      return;
    }

    for (final item in _cart.values) {
      final quantity = _itemQuantity(item);

      if (quantity <= 0) {
        _showMessage('Enter a valid quantity for ${item.name}', isError: true);
        return;
      }

      if (item.trackStock && quantity > item.availableStock) {
        _showMessage(
          'Insufficient stock for ${item.name}. '
          'Available: ${item.availableStock}',
          isError: true,
        );
        return;
      }
    }

    final cash = _cashAmount;
    final upi = _upiAmount;
    final total = _totalAmount;

    if (cash < 0 || upi < 0) {
      _showMessage('Payment cannot be negative', isError: true);
      return;
    }

    if ((cash + upi - total).abs() > 0.009) {
      _showMessage('Cash + UPI must equal ${_money(total)}', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final items = _cart.values.map((item) {
        return {'product_id': item.id, 'quantity': _itemQuantity(item)};
      }).toList();

      final result = await _client.rpc(
        'create_sale',
        params: {
          'p_customer_name': _customerController.text.trim().isEmpty
              ? null
              : _customerController.text.trim(),
          'p_notes': _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          'p_cash_amount': cash,
          'p_upi_amount': upi,
          'p_items': items,
        },
      );

      if (!mounted) return;

      final saleId = result.toString();

      _showMessage('Sale created successfully');

      Navigator.pop(context, true);

      debugPrint('Created sale ID: $saleId');
    } catch (e) {
      if (!mounted) return;

      _showMessage('Unable to create sale: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.oceanBlue),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(
    String label, {
    String? hint,
    Widget? prefixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon,
      labelStyle: const TextStyle(color: AppTheme.secondaryText),
      hintStyle: const TextStyle(color: AppTheme.secondaryText),
      filled: true,
      fillColor: AppTheme.cardColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.oceanBlue),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paymentDifference = _remainingPayment;

    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        title: const Text('New Sale'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionTitle('Customer Details', Icons.person_outline),
            const SizedBox(height: 14),
            TextFormField(
              controller: _customerController,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDecoration(
                'Customer name (optional)',
                hint: 'Enter customer name',
                prefixIcon: const Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              maxLines: 2,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDecoration(
                'Notes (optional)',
                hint: 'Any additional information',
                prefixIcon: const Icon(Icons.notes),
              ),
            ),
            const SizedBox(height: 25),

            _sectionTitle('Add Products', Icons.inventory_2_outlined),
            const SizedBox(height: 14),

            if (_isLoadingProducts)
              const Center(child: CircularProgressIndicator())
            else if (_products.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.cardColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'No active products found. Please add products first.',
                  style: TextStyle(color: Colors.white70),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedProductId,
                      isExpanded: true,
                      dropdownColor: AppTheme.cardColor,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDecoration('Select product'),
                      items: _products.map((product) {
                        final stock = _number(product['stock_quantity']);
                        final track = product['track_stock'] == true;
                        final label = track
                            ? '${product['name']} '
                                  '(Stock: ${_quantityText(stock)})'
                            : '${product['name']} (Non-stock)';

                        return DropdownMenuItem<String>(
                          value: product['id'].toString(),
                          child: Text(label, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() => _selectedProductId = value);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isLoadingProducts ? null : _addProduct,
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.oceanBlue,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),

            const SizedBox(height: 16),

            if (_cart.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.cardColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.shopping_cart_outlined,
                      color: AppTheme.secondaryText,
                      size: 38,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'No products added',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              )
            else
              ..._cart.values.map((item) {
                final quantity = _itemQuantity(item);
                final lineTotal = quantity * item.sellingPrice;

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => _removeProduct(item.id),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Selling price: ${_money(item.sellingPrice)} / ${item.unit}',
                        style: const TextStyle(
                          color: AppTheme.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Text(
                            'Quantity',
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(width: 10),
                          IconButton(
                            onPressed: () =>
                                _changeQuantity(item, quantity - 1),
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              color: AppTheme.oceanBlue,
                            ),
                          ),
                          SizedBox(
                            width: 65,
                            child: TextFormField(
                              controller: item.quantityController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white),
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.all(8),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                _changeQuantity(item, quantity + 1),
                            icon: const Icon(
                              Icons.add_circle_outline,
                              color: AppTheme.oceanBlue,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _money(lineTotal),
                            style: const TextStyle(
                              color: AppTheme.oceanBlue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      if (item.trackStock)
                        Text(
                          'Available stock: ${_quantityText(item.availableStock)} '
                          '${item.unit}',
                          style: const TextStyle(
                            color: AppTheme.secondaryText,
                            fontSize: 11,
                          ),
                        )
                      else
                        const Text(
                          'Non-stock product / service',
                          style: TextStyle(
                            color: AppTheme.secondaryText,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                );
              }),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.cardColor,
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
                      fontSize: 17,
                    ),
                  ),
                  Text(
                    _money(_totalAmount),
                    style: const TextStyle(
                      color: AppTheme.oceanBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),
            _sectionTitle('Payment Details', Icons.payments_outlined),
            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _cart.isEmpty ? null : _setFullCash,
                  child: const Text('Full Cash'),
                ),
                OutlinedButton(
                  onPressed: _cart.isEmpty ? null : _setFullUpi,
                  child: const Text('Full UPI'),
                ),
                OutlinedButton(
                  onPressed: _cart.isEmpty ? null : _setSplitPayment,
                  child: const Text('50 / 50 Split'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _cashController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDecoration(
                      'Cash amount',
                      prefixIcon: const Icon(
                        Icons.money,
                        color: Colors.greenAccent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _upiController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDecoration(
                      'UPI amount',
                      prefixIcon: const Icon(
                        Icons.qr_code,
                        color: AppTheme.oceanBlue,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.cardColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _paymentRow('Sale total', _money(_totalAmount)),
                  const SizedBox(height: 8),
                  _paymentRow('Cash', _money(_cashAmount)),
                  const SizedBox(height: 8),
                  _paymentRow('UPI', _money(_upiAmount)),
                  const Divider(color: Colors.white24, height: 20),
                  _paymentRow(
                    paymentDifference.abs() < 0.009
                        ? 'Payment matched'
                        : paymentDifference > 0
                        ? 'Remaining'
                        : 'Excess payment',
                    _money(paymentDifference.abs()),
                    valueColor: paymentDifference.abs() < 0.009
                        ? Colors.greenAccent
                        : Colors.orangeAccent,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveSale,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.oceanBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  _isSaving ? 'Saving Sale...' : 'Complete Sale',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }

  Widget _paymentRow(
    String label,
    String value, {
    Color valueColor = Colors.white,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppTheme.secondaryText)),
        Text(
          value,
          style: TextStyle(color: valueColor, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _CartItem {
  _CartItem({
    required this.id,
    required this.name,
    required this.unit,
    required this.sellingPrice,
    required this.availableStock,
    required this.trackStock,
  });

  final String id;
  final String name;
  final String unit;
  final double sellingPrice;
  final double availableStock;
  final bool trackStock;

  final TextEditingController quantityController = TextEditingController(
    text: '1',
  );

  double get quantity => double.tryParse(quantityController.text) ?? 0;
}
