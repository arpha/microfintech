import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io' as io;

class FirebaseStorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<String> uploadImage(XFile xFile, String path, {Map<String, String>? metadata}) async {
    final ref = _storage.ref().child(path);
    final settableMetadata = metadata != null
        ? SettableMetadata(customMetadata: metadata)
        : null;
    
    UploadTask uploadTask;
    if (kIsWeb) {
      final data = await xFile.readAsBytes();
      uploadTask = ref.putData(data, settableMetadata);
    } else {
      uploadTask = ref.putFile(io.File(xFile.path), settableMetadata);
    }
    
    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }
}
