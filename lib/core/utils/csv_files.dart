import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

abstract final class CsvFiles {
  static const maxImportBytes = 5 * 1024 * 1024;

  static Future<String?> pickCsv() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
      withData: true,
    );
    if (result == null) return null;

    final file = result.files.single;
    if (!file.name.toLowerCase().endsWith('.csv')) {
      throw const FormatException('Choose a .csv file.');
    }
    if (file.size > maxImportBytes) {
      throw const FormatException('Choose a CSV smaller than 5 MB.');
    }
    final bytes = file.bytes;
    if (bytes == null) {
      throw const FormatException('Could not read the selected CSV file.');
    }
    return utf8.decode(bytes);
  }

  static Future<String?> saveCsv({
    required String fileName,
    required String contents,
  }) => FilePicker.platform.saveFile(
    dialogTitle: 'Save CSV',
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: const ['csv'],
    bytes: Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(contents)]),
  );
}
