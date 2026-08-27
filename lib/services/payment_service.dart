import 'dart:convert';
import 'package:http/http.dart' as http;
import '../app/payment_config.dart';

class PaymentService {
  Future<String?> getSnapToken({
    required String orderId,
    required double amount,
    required String customerName,
    required String customerEmail,
    List<String>? enabledPayments,
  }) async {
    try {
      final String basicAuth = 'Basic ${base64Encode(utf8.encode('${PaymentConfig.serverKey}:'))}';

      final response = await http.post(
        Uri.parse(PaymentConfig.baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': basicAuth,
        },
        body: jsonEncode({
          'transaction_details': {
            'order_id': orderId,
            'gross_amount': amount.toInt(),
          },
          'customer_details': {
            'first_name': customerName,
            'email': customerEmail,
          },
          'callbacks': {
            'finish': PaymentConfig.successUrl,
            'error': PaymentConfig.failureUrl,
            'pending': PaymentConfig.pendingUrl,
          },
          if (enabledPayments != null) 'enabled_payments': enabledPayments,
          'credit_card': {
            'secure': true,
          },
        }),
      );

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data['token'];
      } else {
        print('Midtrans Error: ${response.body}');
        return null;
      }
    } catch (e) {
      print('Payment Service Error: $e');
      return null;
    }
  }

  String getSnapUrl(String token) {
    return '${PaymentConfig.snapUrlPrefix}$token';
  }

  Future<String?> checkTransactionStatus(String orderId) async {
    try {
      final String basicAuth = 'Basic ${base64Encode(utf8.encode('${PaymentConfig.serverKey}:'))}';
      // URL Sandbox status check
      final response = await http.get(
        Uri.parse('https://api.sandbox.midtrans.com/v2/$orderId/status'),
        headers: {
          'Accept': 'application/json',
          'Authorization': basicAuth,
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['transaction_status'];
      }
      return null;
    } catch (e) {
      print('Check Status Error: $e');
      return null;
    }
  }
}
