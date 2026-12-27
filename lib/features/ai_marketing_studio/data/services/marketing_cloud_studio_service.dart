import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class MarketingCloudStudioService {
  static const baseUrl = String.fromEnvironment(
    'TMG_RENDER_BACKEND',
    defaultValue: 'https://tmg-render-backend.onrender.com',
  );

  static Future<File> runTool({
    required String businessId,
    required String idToken,
    required String tool,
    required String inputPath,
    required String outputPath,
    Map<String, Object?> options = const {},
  }) async {
    final bytes = await File(inputPath).readAsBytes();
    if (bytes.length > 50 * 1024 * 1024) {
      throw StateError(
        'Cloud processing limit is 50 MB. Use Windows Studio for larger files.',
      );
    }
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/marketing/studio-tool'),
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'businessId': businessId,
            'tool': tool,
            'fileName': inputPath.split(Platform.pathSeparator).last,
            'fileBase64': base64Encode(bytes),
            'options': options,
          }),
        )
        .timeout(const Duration(minutes: 4));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw StateError(data['error']?.toString() ?? 'Cloud processing failed');
    }
    final out = File(outputPath);
    await out.writeAsBytes(
      base64Decode(data['outputBase64'] as String),
      flush: true,
    );
    return out;
  }
}
