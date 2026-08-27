import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'dart:io' as io;

/// Shows an attachment. 
/// If it's an image, opens an in-app interactive viewer.
/// If it's a PDF or other file, downloads and opens with local app.
void showAttachmentViewer(BuildContext context, {required String url, required String type}) async {
  if (type == 'pdf') {
    if (kIsWeb) {
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return;
    }

    // Show loading snackbar instead of dialog to avoid blocking issues
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    scaffoldMessenger.showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 16),
            Text('Mengunduh PDF...'),
          ],
        ),
        duration: Duration(minutes: 5), // Will be dismissed manually
      ),
    );
    
    try {
      debugPrint('Downloading PDF: $url');
      
      // Download PDF to temp directory
      final response = await http.get(Uri.parse(url));
      
      // Hide loading snackbar
      scaffoldMessenger.hideCurrentSnackBar();
      
      if (response.statusCode == 200) {
        // Get temp directory
        final tempDir = await getTemporaryDirectory();
        final fileName = 'temp_${DateTime.now().millisecondsSinceEpoch}.pdf';
        final file = io.File('${tempDir.path}/$fileName');
        
        // Write bytes to file
        await file.writeAsBytes(response.bodyBytes);
        
        debugPrint('PDF saved to: ${file.path}');
        
        // Open with local PDF viewer - this shows app picker
        final result = await OpenFilex.open(file.path, type: 'application/pdf');
        debugPrint('OpenFilex result: ${result.type} - ${result.message}');
        
        if (result.type != ResultType.done) {
          scaffoldMessenger.showSnackBar(
            SnackBar(content: Text('Tidak dapat membuka PDF: ${result.message}')),
          );
        }
      } else {
        scaffoldMessenger.showSnackBar(
          SnackBar(content: Text('Gagal download PDF (${response.statusCode})')),
        );
      }
    } catch (e) {
      debugPrint('Error opening PDF: $e');
      scaffoldMessenger.hideCurrentSnackBar();
      scaffoldMessenger.showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  } else {
    // Show In-App Preview for Images
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.9),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: CustomNetworkImage(
                imageUrl: url,
                fit: BoxFit.contain,
                placeholder: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
                errorWidget: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.broken_image, color: Colors.white, size: 50),
                      SizedBox(height: 8),
                      Text('Gagal memuat gambar', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
