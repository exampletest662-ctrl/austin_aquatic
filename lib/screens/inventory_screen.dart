import 'package:material_ui/material_ui.dart';

import '../services/supabase_config.dart';
import '../theme/app_theme.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _client = SupabaseConfig.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _categories = [];

  bool _loading = true;
  String _search = '';
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInventory() async {
    try {
      final products = await _client
          .from('products')
          .select('*, categories(name)')
          .eq('is_active', true)
          .order('name');

      final categories = await _client
          .from('categories')
          .select('id, name')
          .eq('is_active', true)
          .order('name');

      if (!mounted) return;

      setState(() {
        _products = List<Map<String, dynamic>>.from(products);
        _categories = List<Map<String, dynamic>>.from(categories);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);
      _message('Unable to load inventory: $e');
    }
  }

  List<Map<String, dynamic>> get _filteredProducts {
    return _products.where((product) {
      final name = (product['name'] ?? '').toString().toLowerCase();
      final category = product['categories']?['name']?.toString() ?? '';

      final matchesSearch = name.contains(_search.toLowerCase());

      final matchesCategory =
          _selectedCategory == 'All' || category == _selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _openProductForm({Map<String, dynamic>? product}) async {
    if (_categories.isEmpty) {
      _message('No categories found. Please add a category first.');
      return;
    }

    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ProductFormScreen(categories: _categories, product: product),
      ),
    );

    if (saved == true) {
      await _loadInventory();
    }
  }

  Future<void> _manageStock(
    Map<String, dynamic> product, {
    required String movementType,
  }) async {
    final quantityController = TextEditingController();
    final noteController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final isStockIn = movementType == 'stock_in';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        title: Text(
          isStockIn ? 'Stock In' : 'Stock Out',
          style: const TextStyle(color: Colors.white),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${product['name']}  •  Available: ${product['stock_quantity']} ${product['unit'] ?? 'piece'}',
                  style: const TextStyle(color: AppTheme.secondaryText),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: quantityController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Quantity'),
                validator: (value) {
                  final quantity = double.tryParse((value ?? '').trim());
                  if (quantity == null || quantity <= 0) {
                    return 'Enter a quantity greater than zero';
                  }
                  if (!isStockIn) {
                    final available =
                        (product['stock_quantity'] as num?)?.toDouble() ?? 0;
                    if (quantity > available) {
                      return 'Not enough stock available';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: noteController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Note (optional)'),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final form = formKey.currentState;
              if (form != null && form.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: Text(isStockIn ? 'ADD STOCK' : 'REMOVE STOCK'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final quantity = double.parse(quantityController.text.trim());
        await _client.rpc(
          'adjust_product_stock',
          params: {
            'p_product_id': product['id'],
            'p_movement_type': movementType,
            'p_quantity': quantity,
            'p_note': noteController.text.trim().isEmpty
                ? null
                : noteController.text.trim(),
          },
        );
        _message(
          isStockIn
              ? 'Stock added successfully.'
              : 'Stock removed successfully.',
        );
        await _loadInventory();
      } catch (e) {
        _message('Unable to update stock: $e');
      }
    }

    quantityController.dispose();
    noteController.dispose();
  }

  Future<void> _showStockHistory(Map<String, dynamic> product) async {
    try {
      final movements = await _client
          .from('stock_movements')
          .select('movement_type, quantity_change, note, created_at')
          .eq('product_id', product['id'])
          .order('created_at', ascending: false)
          .limit(50);

      if (!mounted) return;
      final items = List<Map<String, dynamic>>.from(movements);
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppTheme.cardColor,
          title: Text(
            '${product['name']} History',
            style: const TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: 420,
            child: items.isEmpty
                ? const Text(
                    'No stock movements recorded yet.',
                    style: TextStyle(color: AppTheme.secondaryText),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        const Divider(color: Colors.white12),
                    itemBuilder: (_, index) {
                      final item = items[index];
                      final change =
                          (item['quantity_change'] as num?)?.toDouble() ?? 0;
                      final type =
                          item['movement_type']?.toString() ?? 'movement';
                      final date = DateTime.tryParse(
                        item['created_at']?.toString() ?? '',
                      )?.toLocal();
                      final dateText = date == null
                          ? ''
                          : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          type.replaceAll('_', ' ').toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          '${item['note'] ?? 'No note'}\n$dateText',
                          style: const TextStyle(
                            color: AppTheme.secondaryText,
                            fontSize: 11,
                          ),
                        ),
                        trailing: Text(
                          '${change > 0 ? '+' : ''}$change',
                          style: TextStyle(
                            color: change >= 0
                                ? Colors.greenAccent
                                : Colors.redAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      _message('Unable to load stock history: $e');
    }
  }

  Future<void> _deactivateProduct(Map<String, dynamic> product) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        title: const Text(
          'Deactivate Product',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Do you want to deactivate ${product['name']}?',
          style: const TextStyle(color: AppTheme.secondaryText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _client
          .from('products')
          .update({'is_active': false})
          .eq('id', product['id']);

      _message('Product deactivated successfully.');
      await _loadInventory();
    } catch (e) {
      _message('Unable to deactivate product: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = _filteredProducts;

    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        backgroundColor: AppTheme.navy,
        title: const Text('Inventory'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.oceanBlue),
            )
          : RefreshIndicator(
              onRefresh: _loadInventory,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() => _search = value);
                    },
                    decoration: InputDecoration(
                      hintText: 'Search products...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _search = '');
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  SizedBox(
                    height: 42,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _categoryChip('All'),
                        ..._categories.map(
                          (category) =>
                              _categoryChip(category['name'].toString()),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Products',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${products.length} items',
                        style: const TextStyle(
                          color: AppTheme.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 15),

                  if (products.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: AppTheme.cardColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            color: AppTheme.secondaryText,
                            size: 45,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No products found',
                            style: TextStyle(color: Colors.white),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Add your first product using the button below.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                  ...products.map((product) {
                    final stock = (product['stock_quantity'] as num?) ?? 0;
                    final threshold =
                        (product['low_stock_threshold'] as num?) ?? 0;

                    final unit = product['unit'] ?? 'piece';

                    final outOfStock = stock <= 0;
                    final lowStock = stock > 0 && stock <= threshold;

                    final category = product['categories']?['name'] ?? '';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppTheme.purple,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.water,
                              color: AppTheme.oceanBlue,
                            ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product['name'] ?? '',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                Text(
                                  category,
                                  style: const TextStyle(
                                    color: AppTheme.secondaryText,
                                    fontSize: 11,
                                  ),
                                ),

                                const SizedBox(height: 7),

                                Text(
                                  'Selling Price: ₹${product['selling_price']}',
                                  style: const TextStyle(
                                    color: AppTheme.oceanBlue,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                Text(
                                  'Stock: $stock $unit',
                                  style: const TextStyle(
                                    color: AppTheme.secondaryText,
                                    fontSize: 11,
                                  ),
                                ),

                                if (outOfStock || lowStock)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      outOfStock ? 'OUT OF STOCK' : 'LOW STOCK',
                                      style: TextStyle(
                                        color: outOfStock
                                            ? Colors.redAccent
                                            : AppTheme.orange,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.more_vert,
                              color: Colors.white,
                            ),
                            onSelected: (value) {
                              if (value == 'edit') {
                                _openProductForm(product: product);
                              } else if (value == 'stock_in') {
                                _manageStock(product, movementType: 'stock_in');
                              } else if (value == 'stock_out') {
                                _manageStock(
                                  product,
                                  movementType: 'stock_out',
                                );
                              } else if (value == 'history') {
                                _showStockHistory(product);
                              } else if (value == 'deactivate') {
                                _deactivateProduct(product);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit Product'),
                              ),
                              PopupMenuItem(
                                value: 'stock_in',
                                child: Text('Stock In'),
                              ),
                              PopupMenuItem(
                                value: 'stock_out',
                                child: Text('Stock Out'),
                              ),
                              PopupMenuItem(
                                value: 'history',
                                child: Text('Stock History'),
                              ),
                              PopupMenuDivider(),
                              PopupMenuItem(
                                value: 'deactivate',
                                child: Text('Deactivate'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openProductForm(),
        backgroundColor: AppTheme.oceanBlue,
        foregroundColor: AppTheme.navy,
        icon: const Icon(Icons.add),
        label: const Text(
          'Add Product',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _categoryChip(String name) {
    final selected = _selectedCategory == name;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(name),
        selected: selected,
        onSelected: (_) {
          setState(() => _selectedCategory = name);
        },
        selectedColor: AppTheme.purple,
        backgroundColor: AppTheme.cardColor,
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppTheme.secondaryText,
        ),
      ),
    );
  }
}

// ======================================================
// ADD / EDIT PRODUCT SCREEN
// ======================================================

class ProductFormScreen extends StatefulWidget {
  final List<Map<String, dynamic>> categories;
  final Map<String, dynamic>? product;

  const ProductFormScreen({super.key, required this.categories, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _client = SupabaseConfig.client;

  late final TextEditingController _nameController;
  late final TextEditingController _unitController;
  late final TextEditingController _purchaseController;
  late final TextEditingController _sellingController;
  late final TextEditingController _stockController;
  late final TextEditingController _thresholdController;
  late final TextEditingController _descriptionController;

  int? _categoryId;
  bool _saving = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();

    final product = widget.product;

    _nameController = TextEditingController(
      text: product?['name']?.toString() ?? '',
    );

    _unitController = TextEditingController(
      text: product?['unit']?.toString() ?? 'piece',
    );

    _purchaseController = TextEditingController(
      text: product?['purchase_price']?.toString() ?? '',
    );

    _sellingController = TextEditingController(
      text: product?['selling_price']?.toString() ?? '',
    );

    _stockController = TextEditingController(
      text: product?['stock_quantity']?.toString() ?? '0',
    );

    _thresholdController = TextEditingController(
      text: product?['low_stock_threshold']?.toString() ?? '5',
    );

    _descriptionController = TextEditingController(
      text: product?['description']?.toString() ?? '',
    );

    _categoryId = product?['category_id'] ?? widget.categories.first['id'];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _purchaseController.dispose();
    _sellingController.dispose();
    _stockController.dispose();
    _thresholdController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'This field is required';
    }
    return null;
  }

  String? _numberValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'This field is required';
    }

    final number = double.tryParse(value.trim());

    if (number == null || number < 0) {
      return 'Enter a valid non-negative number';
    }

    return null;
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    bool numeric = false,
    bool required = true,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(labelText: label, hintText: hint),
        validator: required
            ? (numeric ? _numberValidator : _requiredValidator)
            : null,
      ),
    );
  }

  Future<void> _saveProduct() async {
    final form = _formKey.currentState;

    if (form == null || !form.validate()) return;

    if (_categoryId == null) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => _saving = true);

    try {
      final purchase = double.parse(_purchaseController.text.trim());
      final selling = double.parse(_sellingController.text.trim());
      final stock = double.parse(_stockController.text.trim());
      final threshold = double.parse(_thresholdController.text.trim());

      final data = {
        'name': _nameController.text.trim(),
        'category_id': _categoryId,
        'unit': _unitController.text.trim(),
        'purchase_price': purchase,
        'selling_price': selling,
        'stock_quantity': stock,
        'low_stock_threshold': threshold,
        'description': _descriptionController.text.trim(),
        'product_type': 'product',
        'track_stock': true,
      };

      if (!_isEditing) {
        // Create product
        final created = await _client
            .from('products')
            .insert(data)
            .select('id')
            .single();

        // Record opening stock
        if (stock > 0) {
          await _client.from('stock_movements').insert({
            'product_id': created['id'],
            'movement_type': 'opening',
            'quantity_change': stock,
            'note': 'Opening stock',
          });
        }
      } else {
        final oldProduct = widget.product!;

        final oldStock = (oldProduct['stock_quantity'] as num).toDouble();

        final difference = stock - oldStock;

        await _client.from('products').update(data).eq('id', oldProduct['id']);

        if (difference != 0) {
          await _client.from('stock_movements').insert({
            'product_id': oldProduct['id'],
            'movement_type': 'adjustment',
            'quantity_change': difference,
            'note': 'Manual stock adjustment',
          });
        }
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to save product: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        backgroundColor: AppTheme.navy,
        title: Text(_isEditing ? 'Edit Product' : 'Add Product'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Product Information',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 20),

            _buildTextField(label: 'Product Name', controller: _nameController),

            DropdownButtonFormField<int>(
              initialValue: _categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              dropdownColor: AppTheme.cardColor,
              items: widget.categories.map((category) {
                return DropdownMenuItem<int>(
                  value: category['id'] as int,
                  child: Text(category['name'].toString()),
                );
              }).toList(),
              onChanged: (value) {
                setState(() => _categoryId = value);
              },
              validator: (value) =>
                  value == null ? 'Please select a category' : null,
            ),

            const SizedBox(height: 16),

            _buildTextField(
              label: 'Unit',
              controller: _unitController,
              hint: 'piece, pair, packet, bottle, kg...',
            ),

            const SizedBox(height: 12),

            const Text(
              'Pricing',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 16),

            _buildTextField(
              label: 'Purchase Price (₹)',
              controller: _purchaseController,
              numeric: true,
            ),

            _buildTextField(
              label: 'Selling Price (₹)',
              controller: _sellingController,
              numeric: true,
            ),

            const SizedBox(height: 12),

            const Text(
              'Stock Information',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 16),

            _buildTextField(
              label: _isEditing ? 'Current Stock' : 'Opening Stock',
              controller: _stockController,
              numeric: true,
            ),

            _buildTextField(
              label: 'Low Stock Alert Quantity',
              controller: _thresholdController,
              numeric: true,
            ),

            const SizedBox(height: 12),

            const Text(
              'Additional Information',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 16),

            _buildTextField(
              label: 'Description',
              controller: _descriptionController,
              required: false,
              hint: 'Optional product details',
            ),

            const SizedBox(height: 25),

            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _saveProduct,
                child: _saving
                    ? const SizedBox(
                        height: 23,
                        width: 23,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _isEditing ? 'UPDATE PRODUCT' : 'SAVE PRODUCT',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
