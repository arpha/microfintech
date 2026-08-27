// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:convert';

Future<void> saveAndLaunchFile(List<int> bytes, String fileName) async {
  final content = base64Encode(bytes);
  final anchor = html.AnchorElement(
      href: 'data:application/vnd.openxmlformats-officedocument.spreadsheetml.sheet;base64,$content')
    ..setAttribute('download', fileName)
    ..click();
}
