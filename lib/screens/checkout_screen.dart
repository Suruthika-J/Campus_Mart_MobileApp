import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

class CheckoutScreen extends StatefulWidget {
  final Map<String, dynamic> item;
  final String documentId;

  const CheckoutScreen({super.key, required this.item, required this.documentId});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _addressController = TextEditingController();
  final _phoneController   = TextEditingController();

  bool _isLoading       = false;
  bool _isOnlinePayment = false;

  // Razorpay instance
  late Razorpay _razorpay;

  @override
  void initState() {
    super.initState();
    // Initialize Razorpay and attach listeners
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR,   _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  @override
  void dispose() {
    _razorpay.clear();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // ── Converts price string like "₹750" → 75000 paise ──────────────
  int _getPriceInPaise() {
    final raw     = widget.item['price'].toString();
    final cleaned = raw.replaceAll(RegExp(r'[^\d.]'), '');
    final rupees  = double.tryParse(cleaned) ?? 0.0;
    return (rupees * 100).round();
  }

  // ── Validate address and phone before proceeding ──────────────────
  bool _validateForm() {
    if (_addressController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty) {
      _showSnack('Please enter delivery address and contact number', Colors.orange);
      return false;
    }
    if (_phoneController.text.trim().length < 10) {
      _showSnack('Please enter a valid 10-digit phone number', Colors.orange);
      return false;
    }
    return true;
  }

  void _showSnack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color),
    );
  }

  // ── Open Razorpay checkout sheet (no backend needed) ──────────────
  void _startOnlinePayment() {
    if (!_validateForm()) return;

    setState(() { _isLoading = true; _isOnlinePayment = true; });

    final user = FirebaseAuth.instance.currentUser;

    var options = {
      'key':         'rzp_test_XXXXXXXXXXXXXXXX', // ← paste your Razorpay TEST key here
      'amount':      _getPriceInPaise(),           // amount in paise
      'name':        'CampusMart',
      'description': widget.item['title'] ?? 'Product Purchase',
      'prefill': {
        'contact': _phoneController.text.trim(),
        'email':   user?.email ?? '',
        'name':    user?.displayName ?? '',
      },
      'theme': {'color': '#2196F3'},
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      setState(() { _isLoading = false; _isOnlinePayment = false; });
      _showSnack('Could not open payment: $e', Colors.red);
    }
  }

  // ── Called automatically when payment succeeds ────────────────────
  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    // Save order to Firestore with payment details
    _saveOnlineOrder(paymentId: response.paymentId ?? 'N/A');
  }

  // ── Called when payment fails or user cancels ─────────────────────
  void _handlePaymentError(PaymentFailureResponse response) {
    setState(() { _isLoading = false; _isOnlinePayment = false; });
    _showSnack(
      response.code == Razorpay.PAYMENT_CANCELLED
          ? 'Payment cancelled'
          : 'Payment failed: ${response.message ?? "Unknown error"}',
      Colors.red,
    );
  }

  // ── Called when user selects an external wallet ───────────────────
  void _handleExternalWallet(ExternalWalletResponse response) {
    setState(() { _isLoading = false; _isOnlinePayment = false; });
    _showSnack('External wallet: ${response.walletName}', Colors.orange);
  }

  // ── Save online order directly to Firestore ───────────────────────
  Future<void> _saveOnlineOrder({required String paymentId}) async {
    setState(() => _isLoading = true);
    final user = FirebaseAuth.instance.currentUser;

    try {
      await FirebaseFirestore.instance.collection('orders').add({
        'itemId':            widget.documentId,
        'itemTitle':         widget.item['title'],
        'itemPrice':         widget.item['price'],
        'imageUrl':          widget.item['imageUrl'],
        'buyerId':           user?.uid,
        'buyerEmail':        user?.email,
        'sellerId':          widget.item['sellerId'],
        'sellerEmail':       widget.item['sellerEmail'],
        'address':           _addressController.text.trim(),
        'phone':             _phoneController.text.trim(),
        'paymentMethod':     'Razorpay Online',
        'razorpayPaymentId': paymentId,   // store payment ID for reference
        'createdAt':         FieldValue.serverTimestamp(),
        'status':            'Pending',
        'notificationSent':  false,
      });

      if (mounted) _showSuccess(paymentId: paymentId);

    } catch (e) {
      _showSnack('Order saving failed: $e', Colors.red);
    } finally {
      if (mounted) setState(() { _isLoading = false; _isOnlinePayment = false; });
    }
  }

  // ── COD order (unchanged from original) ──────────────────────────
  Future<void> _confirmCODOrder() async {
    if (!_validateForm()) return;

    setState(() => _isLoading = true);
    final user = FirebaseAuth.instance.currentUser;

    try {
      await FirebaseFirestore.instance.collection('orders').add({
        'itemId':           widget.documentId,
        'itemTitle':        widget.item['title'],
        'itemPrice':        widget.item['price'],
        'imageUrl':         widget.item['imageUrl'],
        'buyerId':          user?.uid,
        'buyerEmail':       user?.email,
        'sellerId':         widget.item['sellerId'],
        'sellerEmail':      widget.item['sellerEmail'],
        'address':          _addressController.text.trim(),
        'phone':            _phoneController.text.trim(),
        'paymentMethod':    'Cash on Delivery',
        'createdAt':        FieldValue.serverTimestamp(),
        'status':           'Pending',
        'notificationSent': false,
      });

      if (mounted) _showSuccess();
    } catch (e) {
      _showSnack('Error placing order: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Success dialog ────────────────────────────────────────────────
  void _showSuccess({String? paymentId}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade600, size: 28),
            const SizedBox(width: 12),
            const Text('Order Placed!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              paymentId != null
                  ? 'Payment successful! Your order is confirmed.'
                  : 'Your Cash on Delivery order is confirmed.',
            ),
            if (paymentId != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Payment ID: $paymentId',
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'The seller has been notified and will contact you soon.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            child: const Text('Back to Home'),
          ),
        ],
      ),
    );
  }

  // ── UI ────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // Product card
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          widget.item['imageUrl'] ?? '',
                          width: 80, height: 80, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                          const Icon(Icons.image_not_supported, size: 40),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.item['title'] ?? '',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.item['price'] ?? '',
                              style: const TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),
              const Text('Delivery Information',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),

              // Address field
              TextField(
                controller: _addressController,
                decoration: InputDecoration(
                  labelText: 'Hostel/Room No/Department',
                  hintText: 'e.g., Hostel A, Room 203',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.location_on),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),

              // Phone field
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                decoration: InputDecoration(
                  labelText: 'Contact Number',
                  hintText: '10-digit mobile number',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.phone),
                  counterText: '',
                ),
              ),

              const SizedBox(height: 24),
              const Text('Choose Payment Method',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),

              // Pay Online button
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _startOnlinePayment,
                icon: _isLoading && _isOnlinePayment
                    ? const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                )
                    : const Icon(Icons.payment),
                label: Text(
                  _isLoading && _isOnlinePayment
                      ? 'Processing...'
                      : 'Pay Online  (UPI / Card / Wallet)',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 54),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),

              const SizedBox(height: 8),

              // Secure label
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock, size: 14, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text(
                    'Powered by Razorpay',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // OR divider
              Row(children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('OR',
                      style: TextStyle(color: Colors.grey.shade500)),
                ),
                const Expanded(child: Divider()),
              ]),

              const SizedBox(height: 16),

              // COD button
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _confirmCODOrder,
                icon: _isLoading && !_isOnlinePayment
                    ? const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                )
                    : const Icon(Icons.local_shipping),
                label: Text(
                  _isLoading && !_isOnlinePayment
                      ? 'Placing Order...'
                      : 'Cash on Delivery (COD)',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 54),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}