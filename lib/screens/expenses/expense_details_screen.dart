import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/app_theme.dart';
import 'add_expense_screen.dart';

class ExpenseDetailsScreen extends StatefulWidget {
  final String expenseId;

  const ExpenseDetailsScreen({super.key, required this.expenseId});

  @override
  State<ExpenseDetailsScreen> createState() => _ExpenseDetailsScreenState();
}

class _ExpenseDetailsScreenState extends State<ExpenseDetailsScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  Map<String, dynamic>? _expense;
  bool _loading = true;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _loadExpense();
  }

  Future<void> _loadExpense() async {
    try {
      final response = await _supabase
          .from('expenses')
          .select()
          .eq('id', widget.expenseId)
          .single();

      if (!mounted) return;

      setState(() {
        _expense = response;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to load expense: $e')));
    }
  }

  String _formatAmount(dynamic amount) {
    final value = double.tryParse('$amount') ?? 0;
    return '₹${value.toStringAsFixed(2)}';
  }

  String _formatDate(dynamic date) {
    if (date == null) return '-';

    final parsed = DateTime.tryParse(date.toString());
    if (parsed == null) return '-';

    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/'
        '${parsed.year}';
  }

  Future<void> _editExpense() async {
    if (_expense == null) return;

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AddExpenseScreen(expense: _expense)),
    );

    if (result == true) {
      await _loadExpense();

      if (!mounted) return;

      setState(() {});
    }
  }

  Future<void> _deleteExpense() async {
    if (_expense == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.cardColor,
          title: const Text(
            'Delete Expense?',
            style: TextStyle(color: Colors.white),
          ),
          content: const Text(
            'Are you sure you want to delete this expense? '
            'This action cannot be undone.',
            style: TextStyle(color: AppTheme.secondaryText),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Delete',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    setState(() => _deleting = true);

    try {
      await _supabase.from('expenses').delete().eq('id', widget.expenseId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Expense deleted successfully')),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() => _deleting = false);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to delete expense: $e')));
    }
  }

  Widget _detailRow(String title, String value, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, color: AppTheme.oceanBlue, size: 20),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppTheme.secondaryText,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: AppTheme.navy,
        appBar: AppBar(
          backgroundColor: AppTheme.navy,
          foregroundColor: Colors.white,
          title: const Text('Expense Details'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_expense == null) {
      return Scaffold(
        backgroundColor: AppTheme.navy,
        appBar: AppBar(
          backgroundColor: AppTheme.navy,
          foregroundColor: Colors.white,
          title: const Text('Expense Details'),
        ),
        body: const Center(
          child: Text(
            'Expense not found',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    final isCash = _expense!['payment_method'] == 'cash';

    return Scaffold(
      backgroundColor: AppTheme.navy,
      appBar: AppBar(
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        title: const Text(
          'Expense Details',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: _editExpense,
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Expense',
          ),
          IconButton(
            onPressed: _deleting ? null : _deleteExpense,
            icon: _deleting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Delete Expense',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [AppTheme.purple, AppTheme.oceanBlue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  color: Colors.white,
                  size: 35,
                ),
                const SizedBox(height: 12),
                Text(
                  _expense!['title'] ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _formatAmount(_expense!['amount']),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isCash ? 'CASH PAYMENT' : 'UPI PAYMENT',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.cardColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Expense Information',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Divider(color: Colors.white12, height: 25),
                _detailRow(
                  'Expense Title',
                  _expense!['title'] ?? '-',
                  icon: Icons.receipt_outlined,
                ),
                _detailRow(
                  'Category',
                  _expense!['category'] ?? '-',
                  icon: Icons.category_outlined,
                ),
                _detailRow(
                  'Amount',
                  _formatAmount(_expense!['amount']),
                  icon: Icons.currency_rupee,
                ),
                _detailRow(
                  'Payment Method',
                  isCash ? 'Cash' : 'UPI',
                  icon: isCash
                      ? Icons.payments_outlined
                      : Icons.account_balance_wallet_outlined,
                ),
                _detailRow(
                  'Expense Date',
                  _formatDate(_expense!['expense_date']),
                  icon: Icons.calendar_month,
                ),
                _detailRow(
                  'Notes',
                  (_expense!['notes'] == null ||
                          _expense!['notes'].toString().isEmpty)
                      ? 'No notes'
                      : _expense!['notes'].toString(),
                  icon: Icons.notes,
                ),
                _detailRow(
                  'Created At',
                  _formatDate(_expense!['created_at']),
                  icon: Icons.access_time,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _editExpense,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit Expense'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.oceanBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
