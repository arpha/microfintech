class PaymentConfig {
  // Masukkan Client Key dan Server Key dari Dashboard Midtrans Anda
  static const String clientKey = 'Mid-client-zsFTTzGfU5Fkfdqb';
  static const String serverKey = 'YOUR_MIDTRANS_SERVER_KEY';
  
  // Gunakan URL Sandbox untuk pengujian
  static const String baseUrl = 'https://app.sandbox.midtrans.com/snap/v1/transactions';
  static const String snapUrlPrefix = 'https://app.sandbox.midtrans.com/snap/v2/vtweb/';
  
  // Status URL untuk Webview
  static const String successUrl = 'http://example.com/success';
  static const String pendingUrl = 'http://example.com/pending';
  static const String failureUrl = 'http://example.com/failure';
}
