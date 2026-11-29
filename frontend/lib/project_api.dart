
import 'dart:convert';
import 'package:http/http.dart' as http;

class ProjectApi {
  // Your laptop's Wi-Fi IPv4 address
  static const String baseUrl = 'http://192.168.10.10:5000';

  static Future<Map<String, dynamic>> predictProjectRisk(
    Map<String, dynamic> projectData,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/predict'),
          headers: {
            'Content-Type': 'application/json',
          },
          body: jsonEncode(projectData),
        )
        .timeout(const Duration(seconds: 30));

    final data = jsonDecode(response.body);

    if (response.statusCode == 200 &&
        data['status'] == 'success') {
      return Map<String, dynamic>.from(data['result']);
    }

    throw Exception(
      data['message'] ?? 'Project risk prediction failed',
    );
  }
}

