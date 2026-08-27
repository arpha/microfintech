import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io' as io;
import 'package:flutter_image_compress/flutter_image_compress.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<String> uploadFile({
    required String destination, // Storage path
    XFile? xFile, // Preferred for both
    Uint8List? bytes, // Fallback for Web
    Map<String, String>? metadata, // Custom metadata (e.g. uploaderId)
  }) async {
    try {
      final ref = _storage.ref(destination);
      final settableMetadata = metadata != null
          ? SettableMetadata(customMetadata: metadata)
          : null;
      
      UploadTask task;
      
      if (kIsWeb) {
        if (bytes != null) {
          task = ref.putData(bytes, settableMetadata);
        } else if (xFile != null) {
          final data = await xFile.readAsBytes();
          task = ref.putData(data, settableMetadata);
        } else {
          throw Exception('No data provided for web upload');
        }
      } else {
        if (xFile != null) {
          // Check if it's an image to compress
          if (_isImage(xFile.path)) {
            final compressedBytes = await FlutterImageCompress.compressWithFile(
              xFile.path,
              minWidth: 1280,
              minHeight: 1280,
              quality: 80,
            );
            
            if (compressedBytes != null) {
              debugPrint('Image compressed: ${io.File(xFile.path).lengthSync()} -> ${compressedBytes.length}');
              task = ref.putData(compressedBytes, settableMetadata);
            } else {
              task = ref.putFile(io.File(xFile.path), settableMetadata);
            }
          } else {
            task = ref.putFile(io.File(xFile.path), settableMetadata);
          }
        } else if (bytes != null) {
          task = ref.putData(bytes, settableMetadata);
        } else {
          throw Exception('No data provided for mobile upload');
        }
      }

      final snapshot = await task.whenComplete(() {});
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      debugPrint('Error uploading file: $e');
      rethrow;
    }
  }

  bool _isImage(String path) {
    final ext = path.toLowerCase();
    return ext.endsWith('.jpg') || 
           ext.endsWith('.jpeg') || 
           ext.endsWith('.png') || 
           ext.endsWith('.heic') || 
           ext.endsWith('.webp');
  }

  Future<void> deleteFile(String url) async {
    try {
      await _storage.refFromURL(url).delete();
    } catch (e) {
      print('Error deleting file: $e');
    }
  }
}
