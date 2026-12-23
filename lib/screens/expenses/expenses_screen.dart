import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/app_theme.dart';
import 'add_expense_screen.dart';
import 'expense_details_screen.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _expenses = [];
  bool _loading = true;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadExpenses() async {
    if (mounted) {
      setState(() => _loading = true);
    }

    try {
      final response = await _supabase
          .from('expenses')
          .select()
          .order('expense_date', ascending: false)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        _expenses = List<Map<String, dynamic>>.from(response);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to load expenses: $e')));
    }
  }

  double _amount(String paymentMethod) {
    return _expenses
        .where((expense) => expense['payment_method'] == paymentMethod)
        .fold<double>(
          0,
          (sum, expense) =>
              sum + (double.tryParse('${expense['amount']}') ?? 0),
        );
  }

  double get _totalExpenses {
    return _expenses.fold<double>(
      0,
      (sum, expense) => sum + (double.tryParse('${expense['amount']}') ?? 0),
    );
  }

  List<Map<String, dynamic>> get _filteredExpenses {
    final query = _searchController.text.trim().toLowerCase();

    return _expenses.where((expense) {
      final title = '${expense['title'] ?? ''}'.toLowerCase();
      final category = '${expense['category'] ?? ''}'.toLowerCase();
      final notes = '${expense['notes'] ?? ''}'.toLowerCase();
      final method = '${expense['payment_method'] ?? ''}'.toLowerCase();

      final matchesSearch =
          title.contains(query) ||
          category.contains(query) ||
          notes.contains(query);

      final matchesFilter = _filter == 'All' || method == _filter.toLowerCase();

      return matchesSearch && matchesFilter;
    }).toList();
  }

  String _formatAmount(double amount) {
    return '₹${amount.toStringAsFixed(2)}';
  }

  String _formatDate(dynamic date) {
    if (date == null) return '-';

    final parsed = DateTime.tryParse(date.toString());
    if (parsed == null) return '-';

    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/'
        '${parsed.year}';
  }

  Future<void> _addExpense() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
    );

    if (result == true) {
      _loadExpenses();
    }
  }

  Future<void> _openDetails(Map<String, dynamic> expense) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseDetailsScreen(expenseId: expense['id']),
      ),
    );

    if (result == true) {
      _loadExpenses();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredExpenses;

    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        title: const Text(
          'Expenses',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(onPressed: _loadExpenses, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addExpense,
        backgroundColor: AppTheme.oceanBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadExpenses,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildSummary(),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Search expenses...',
                      hintStyle: const TextStyle(color: AppTheme.secondaryText),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: AppTheme.oceanBlue,
                      ),
                      filled: true,
                      fillColor: AppTheme.cardColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    children: ['All', 'Cash', 'UPI'].map((filter) {
                      final selected = _filter == filter;

                      return ChoiceChip(
                        label: Text(filter),
                        selected: selected,
                        onSelected: (_) {
                          setState(() => _filter = filter);
                        },
                        selectedColor: AppTheme.oceanBlue,
                        backgroundColor: AppTheme.cardColor,
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : AppTheme.secondaryText,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Expense History',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${filtered.length} records',
                        style: const TextStyle(color: AppTheme.secondaryText),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    _buildEmptyState()
                  else
                    ...filtered.map(_buildExpenseCard),
                  const SizedBox(height: 85),
                ],
              ),
      ),
    );
  }

  Widget _buildSummary() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [AppTheme.purple, AppTheme.oceanBlue],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total Expenses',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Text(
                _formatAmount(_totalExpenses),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${_expenses.length} expense records',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _paymentCard(
                'Cash',
                _amount('cash'),
                Icons.payments_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _paymentCard(
                'UPI',
                _amount('upi'),
                Icons.account_balance_wallet_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _paymentCard(String title, double amount, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.oceanBlue),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(color: AppTheme.secondaryText)),
          const SizedBox(height: 5),
          Text(
            _formatAmount(amount),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseCard(Map<String, dynamic> expense) {
    final isCash = expense['payment_method'] == 'cash';
    final amount = double.tryParse('${expense['amount']}') ?? 0;

    return Card(
      color: AppTheme.cardColor,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        onTap: () => _openDetails(expense),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
        leading: CircleAvatar(
          backgroundColor: AppTheme.navy,
          child: Icon(
            isCash ? Icons.payments_outlined : Icons.account_balance_wallet,
            color: AppTheme.oceanBlue,
          ),
        ),
        title: Text(
          expense['title'] ?? '',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${expense['category']} • ${_formatDate(expense['expense_date'])}\n'
          '${isCash ? 'Cash' : 'UPI'}',
          style: const TextStyle(color: AppTheme.secondaryText, height: 1.6),
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _formatAmount(amount),
              style: const TextStyle(
                color: Colors.orangeAccent,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppTheme.secondaryText,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            color: AppTheme.oceanBlue,
            size: 45,
          ),
          SizedBox(height: 12),
          Text(
            'No expenses found',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 5),
          Text(
            'Add your first business expense.',
            style: TextStyle(color: AppTheme.secondaryText),
          ),
        ],
      ),
    );
  }
}
