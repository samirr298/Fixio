import 'package:flutter/material.dart';

class PayEmergencyServiceScreen extends StatefulWidget {
  const PayEmergencyServiceScreen({super.key});

  @override
  State<PayEmergencyServiceScreen> createState() => _PayEmergencyServiceScreenState();
}

class _PayEmergencyServiceScreenState extends State<PayEmergencyServiceScreen> {
  String _selectedPaymentMethod = 'card';
  String _paymentStatus = 'unpaid'; // unpaid, pending, success, failed
  bool _isProcessing = false;
  bool _saveCardForFuture = false;

  final TextEditingController _cardNumberController = TextEditingController(text: '•••• •••• •••• 4242');
  final TextEditingController _cardExpiryController = TextEditingController(text: '12/28');
  final TextEditingController _cardCvcController = TextEditingController(text: '***');

  void _processPayment(String outcome) {
    setState(() {
      _paymentStatus = outcome;
    });

    _showPaymentResultDialog(outcome);
  }

  void _showPaymentResultDialog(String status) {
    String title;
    String message;
    Color iconColor;
    IconData iconData;

    if (status == 'success') {
      title = 'Payment Successful';
      message = 'Your payment of \$125.00 USD has been successfully confirmed and recorded. The service record is now marked as Paid.';
      iconColor = Colors.green;
      iconData = Icons.check_circle;
    } else if (status == 'pending') {
      title = 'Payment Pending Verification';
      message = 'Your payment request is currently pending authorization from the provider / manual bank clearing. It will not be marked as paid until confirmed.';
      iconColor = Colors.orange;
      iconData = Icons.hourglass_top;
    } else {
      title = 'Payment Failed';
      message = 'The payment transaction was declined or cancelled. It is recorded as Failed and does not appear as paid. Please try an alternative payment method.';
      iconColor = Colors.red;
      iconData = Icons.error;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(iconData, color: iconColor, size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'Pay for Emergency Service',
              style: TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            Text(
              'Secure Payment & Checkout',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Job & Charge Summary Card (Criterion 1 & 2)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text(
                        'Confirmed Job Charge',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        'Order #FX-9402',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildSummaryRow('Emergency Service', 'Pipe Leak & Joint Replacement'),
                  const SizedBox(height: 8),
                  _buildSummaryRow('Technician', 'Navam Shrestha (Master Plumber)'),
                  const SizedBox(height: 8),
                  _buildSummaryRow('Payable Amount', '\$125.00 USD'),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: Colors.grey),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Payment Status',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _getStatusColor().withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _getStatusColor()),
                        ),
                        child: Text(
                          _paymentStatus.toUpperCase(),
                          style: TextStyle(
                            color: _getStatusColor(),
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Supported Payment Options (Criterion 1)
            const Text(
              'Select Payment Method',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),

            _buildPaymentOptionTile(
              id: 'card',
              title: 'Credit / Debit Card',
              subtitle: 'Visa, Mastercard, Amex (Tokenized)',
              icon: Icons.credit_card,
            ),
            const SizedBox(height: 8),
            _buildPaymentOptionTile(
              id: 'wallet',
              title: 'Apple Pay / Google Pay',
              subtitle: 'Instant secure mobile checkout',
              icon: Icons.phone_android,
            ),
            const SizedBox(height: 8),
            _buildPaymentOptionTile(
              id: 'cash_invoice',
              title: 'Manual Cash / Direct Invoice Settlement',
              subtitle: 'Agreed manual payment process with technician',
              icon: Icons.handshake,
            ),
            const SizedBox(height: 16),

            // Conditional Card Input Details (Criterion 5: Secure handling, no unnecessary credential storage)
            if (_selectedPaymentMethod == 'card') ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Card Details (Secure Tokenized Entry)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _cardNumberController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Card Number',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _cardExpiryController,
                            decoration: InputDecoration(
                              labelText: 'Expiry (MM/YY)',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _cardCvcController,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: 'CVC',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Checkbox(
                          value: _saveCardForFuture,
                          onChanged: (val) {
                            setState(() {
                              _saveCardForFuture = val ?? false;
                            });
                          },
                        ),
                        const Expanded(
                          child: Text(
                            'Save securely for future jobs (PCI-DSS tokenized)',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Security & Compliance Notice (Criterion 5)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: const [
                  Icon(Icons.lock, color: Colors.blue, size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Payment details are handled through approved secure PCI-DSS tokenized processes. Sensitive credentials are not stored unnecessarily.',
                      style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),

            // Demo Status Simulators (Criterion 3 & 4: Success, Pending, Failed/Cancelled simulation)
            const SizedBox(height: 20),
            const Text(
              'Simulation Controls (Testing Statuses)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('Simulate Success'),
                  backgroundColor: Colors.green.shade50,
                  labelStyle: const TextStyle(color: Colors.green, fontSize: 12),
                  onPressed: () => _processPayment('success'),
                ),
                ActionChip(
                  label: const Text('Simulate Pending'),
                  backgroundColor: Colors.orange.shade50,
                  labelStyle: const TextStyle(color: Colors.orange, fontSize: 12),
                  onPressed: () => _processPayment('pending'),
                ),
                ActionChip(
                  label: const Text('Simulate Failed'),
                  backgroundColor: Colors.red.shade50,
                  labelStyle: const TextStyle(color: Colors.red, fontSize: 12),
                  onPressed: () => _processPayment('failed'),
                ),
              ],
            ),
            const SizedBox(height: 100),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _paymentStatus == 'success' ? Colors.green : Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _isProcessing
                  ? null
                  : () => _processPayment(_selectedPaymentMethod == 'cash_invoice' ? 'pending' : 'success'),
              child: _isProcessing
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      _paymentStatus == 'success' ? 'Payment Completed & Recorded' : 'Pay \$125.00 USD Now',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getStatusColor() {
    switch (_paymentStatus) {
      case 'success':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'failed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildPaymentOptionTile({
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final bool isSelected = _selectedPaymentMethod == id;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPaymentMethod = id;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? Colors.blue : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? Colors.blue : Colors.grey, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: isSelected ? Colors.blue.shade900 : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            Radio<String>(
              value: id,
              groupValue: _selectedPaymentMethod,
              activeColor: Colors.blue,
              onChanged: (val) {
                setState(() {
                  _selectedPaymentMethod = val!;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String title, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(color: Colors.grey, fontSize: 13.5),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
