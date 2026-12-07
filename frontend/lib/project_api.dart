import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_service.dart';

class ProjectApi {
  static final String baseUrl = ApiConfig.baseUrl;

  // ==================================================
  // COMMON API REQUEST HANDLER
  // ==================================================

  static Future<Map<String, dynamic>> _request({
    required String method,
    required String endpoint,
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final headers = <String, String>{'Content-Type': 'application/json'};

    if (authenticated) {
      final token = await AuthService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception('Please login again to continue.');
      }

      headers['Authorization'] = 'Bearer $token';
    }

    final request = http.Request(method, Uri.parse('$baseUrl$endpoint'));

    request.headers.addAll(headers);

    if (body != null) {
      request.body = jsonEncode(body);
    }

    try {
      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 30),
      );

      final response = await http.Response.fromStream(streamedResponse);

      return _decodeResponse(response);
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }

      throw Exception('Unable to connect to ProjectShield server.');
    }
  }

  static Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> data;

    try {
      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid server response.');
      }

      data = decoded;
    } catch (_) {
      throw Exception(
        'Unable to understand server response. '
        'HTTP ${response.statusCode}.',
      );
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        data['status'] == 'success') {
      return data;
    }

    throw Exception(
      data['message']?.toString() ??
          'Request failed. HTTP ${response.statusCode}.',
    );
  }

  // ==================================================
  // 1. MACHINE LEARNING RISK PREDICTION
  // ==================================================

  static Future<Map<String, dynamic>> predictProjectRisk(
    Map<String, dynamic> projectData,
  ) async {
    final response = await _request(
      method: 'POST',
      endpoint: '/predict',
      body: projectData,
      authenticated: false,
    );

    return Map<String, dynamic>.from(response['result'] ?? {});
  }

  // ==================================================
  // 2. CREATE PROJECT
  // ==================================================

  static Future<Map<String, dynamic>> createProject({
    required String name,
    String description = '',
  }) async {
    final response = await _request(
      method: 'POST',
      endpoint: '/projects',
      body: {'name': name, 'description': description},
    );

    return Map<String, dynamic>.from(response['project']);
  }

  // ==================================================
  // 3. GET ALL PROJECTS
  // ==================================================

  static Future<List<dynamic>> getProjects() async {
    final response = await _request(method: 'GET', endpoint: '/projects');

    return List<dynamic>.from(response['projects'] ?? []);
  }

  // ==================================================
  // 4. GET PROJECT DETAILS
  // ==================================================

  static Future<Map<String, dynamic>> getProject(int projectId) async {
    return _request(method: 'GET', endpoint: '/projects/$projectId');
  }

  // ==================================================
  // 5. ADD TEAM MEMBER
  // ==================================================

  static Future<Map<String, dynamic>> addProjectMember({
    required int projectId,
    required String email,
  }) async {
    final response = await _request(
      method: 'POST',
      endpoint: '/projects/$projectId/members',
      body: {'email': email},
    );

    return Map<String, dynamic>.from(response['member']);
  }

  // ==================================================
  // 6. GET TEAM MEMBERS
  // ==================================================

  static Future<Map<String, dynamic>> getProjectMembers(int projectId) async {
    return _request(method: 'GET', endpoint: '/projects/$projectId/members');
  }

  // ==================================================
  // 7. CREATE AND ASSIGN TASK
  // ==================================================

  static Future<Map<String, dynamic>> createTask({
    required int projectId,
    required String title,
    String description = '',
    required int assignedTo,
    String priority = 'medium',
    String? startDate,
    String? dueDate,
    int complexity = 3,
  }) async {
    final response = await _request(
      method: 'POST',
      endpoint: '/projects/$projectId/tasks',
      body: {
        'title': title,
        'description': description,
        'assigned_to': assignedTo,
        'priority': priority,
        'start_date': startDate,
        'due_date': dueDate,
        'complexity': complexity,
      },
    );

    return Map<String, dynamic>.from(response['task']);
  }

  // ==================================================
  // 8. GET PROJECT TASKS
  // ==================================================

  static Future<Map<String, dynamic>> getProjectTasks(int projectId) async {
    return _request(method: 'GET', endpoint: '/projects/$projectId/tasks');
  }

  // ==================================================
  // 9. GET INDIVIDUAL TASK
  // ==================================================

  static Future<Map<String, dynamic>> getTask(int taskId) async {
    final response = await _request(method: 'GET', endpoint: '/tasks/$taskId');

    return Map<String, dynamic>.from(response['task']);
  }

  // ==================================================
  // 10. UPDATE TASK
  // ==================================================

  static Future<Map<String, dynamic>> updateTask({
    required int taskId,
    required Map<String, dynamic> updates,
  }) async {
    final response = await _request(
      method: 'PUT',
      endpoint: '/tasks/$taskId',
      body: updates,
    );

    return Map<String, dynamic>.from(response['task']);
  }

  // ==================================================
  // 11. RECORD PROJECT MONITORING UPDATE
  // ==================================================

  static Future<Map<String, dynamic>> createMonitoringUpdate({
    required int projectId,
    double? actualBudget,
    double? completionPercentage,
    double? qualityScore,
    int? scheduleDelayDays,
    String? workCompleted,
    String? workInProgress,
    String? blockers,
    String? resourceIssues,
    String? delayInformation,
    String? remarks,
    String? notes,
  }) async {
    final body = <String, dynamic>{};

    if (actualBudget != null) {
      body['actual_budget'] = actualBudget;
    }

    if (completionPercentage != null) {
      body['completion_percentage'] = completionPercentage;
    }

    if (qualityScore != null) {
      body['quality_score'] = qualityScore;
    }

    if (scheduleDelayDays != null) {
      body['schedule_delay_days'] = scheduleDelayDays;
    }

    if (notes != null) {
      body['notes'] = notes;
    }

    if (workCompleted != null) {
      body['work_completed'] = workCompleted;
    }

    if (workInProgress != null) {
      body['work_in_progress'] = workInProgress;
    }

    if (blockers != null) {
      body['blockers'] = blockers;
    }

    if (resourceIssues != null) {
      body['resource_issues'] = resourceIssues;
    }

    if (delayInformation != null) {
      body['delay_information'] = delayInformation;
    }

    if (remarks != null) {
      body['remarks'] = remarks;
    }

    final response = await _request(
      method: 'POST',
      endpoint: '/projects/$projectId/monitoring',
      body: body,
    );

    return Map<String, dynamic>.from(response['monitoring']);
  }

  // ==================================================
  // 12. GET MONITORING HISTORY
  // ==================================================

  static Future<Map<String, dynamic>> getMonitoringHistory(
    int projectId,
  ) async {
    return _request(method: 'GET', endpoint: '/projects/$projectId/monitoring');
  }

  // ==================================================
  // 13. GET LATEST MONITORING UPDATE
  // ==================================================

  static Future<Map<String, dynamic>?> getLatestMonitoringUpdate(
    int projectId,
  ) async {
    final response = await _request(
      method: 'GET',
      endpoint: '/projects/$projectId/monitoring/latest',
    );

    final monitoring = response['monitoring'];

    if (monitoring == null) {
      return null;
    }

    return Map<String, dynamic>.from(monitoring);
  }

  static Future<Map<String, dynamic>> getMonitoringDashboard(
    int projectId,
  ) async {
    final response = await _request(
      method: 'GET',
      endpoint: '/projects/$projectId/monitoring/dashboard',
    );

    return Map<String, dynamic>.from(response['dashboard'] ?? {});
  }

  static Future<List<dynamic>> getNotifications() async {
    final response = await _request(method: 'GET', endpoint: '/notifications');

    return List<dynamic>.from(response['notifications'] ?? []);
  }

  static Future<void> markNotificationRead(int notificationId) async {
    await _request(
      method: 'POST',
      endpoint: '/notifications/$notificationId/read',
    );
  }

  static Future<List<dynamic>> getCompletionRequests(int projectId) async {
    final response = await _request(
      method: 'GET',
      endpoint: '/projects/$projectId/completion-requests',
    );

    final requests = response['requests'] ?? response['completion_requests'];
    return List<dynamic>.from(requests ?? []);
  }

  static Future<Map<String, dynamic>> requestProjectCompletion({
    required int projectId,
    String requestNote = '',
  }) async {
    return _request(
      method: 'POST',
      endpoint: '/projects/$projectId/completion-requests',
      body: {'request_note': requestNote},
    );
  }

  static Future<Map<String, dynamic>> approveCompletionRequest({
    required int projectId,
    required int requestId,
    Map<String, dynamic> evaluation = const {},
  }) async {
    return _request(
      method: 'POST',
      endpoint:
          '/projects/$projectId/completion-requests/$requestId/approve',
      body: evaluation,
    );
  }

  static Future<Map<String, dynamic>> rejectCompletionRequest({
    required int projectId,
    required int requestId,
    required String reviewNote,
  }) async {
    return _request(
      method: 'POST',
      endpoint:
          '/projects/$projectId/completion-requests/$requestId/reject',
      body: {'review_note': reviewNote},
    );
  }

  // ==================================================
  // 14. GET ACHIEVEMENT REPORT
  // ==================================================

  static Future<Map<String, dynamic>> getAchievementReport(
    int projectId,
  ) async {
    return _request(
      method: 'GET',
      endpoint: '/projects/$projectId/achievement-report',
    );
  }

  // ==================================================
  // 15. GET PROJECT PROFILE
  // ==================================================

  static Future<Map<String, dynamic>> getProjectProfile(int projectId) async {
    final response = await _request(
      method: 'GET',
      endpoint: '/projects/$projectId/profile',
    );

    return Map<String, dynamic>.from(response['profile'] ?? {});
  }

  // ==================================================
  // 16. SAVE PROJECT PROFILE
  // ==================================================

  static Future<Map<String, dynamic>> saveProjectProfile({
    required int projectId,
    required Map<String, dynamic> profile,
  }) async {
    final response = await _request(
      method: 'PUT',
      endpoint: '/projects/$projectId/profile',
      body: profile,
    );

    return Map<String, dynamic>.from(response['profile'] ?? {});
  }

  // ==================================================
  // 17. GET ADAPTIVE QUESTIONNAIRE
  // ==================================================

  static Future<Map<String, dynamic>> getAdaptiveQuestionnaire(
    int projectId,
  ) async {
    return _request(
      method: 'GET',
      endpoint: '/projects/$projectId/questionnaire',
    );
  }

  // ==================================================
  // 18. SAVE ADAPTIVE QUESTIONNAIRE
  // ==================================================

  static Future<Map<String, dynamic>> saveAdaptiveQuestionnaire({
    required int projectId,
    required Map<String, dynamic> answers,
  }) async {
    return _request(
      method: 'PUT',
      endpoint: '/projects/$projectId/questionnaire',
      body: {'answers': answers},
    );
  }

  // ==================================================
  // 19. GET PROJECT COMPLETENESS
  // ==================================================

  static Future<Map<String, dynamic>> getProjectCompleteness(
    int projectId,
  ) async {
    return _request(
      method: 'GET',
      endpoint: '/projects/$projectId/completeness',
    );
  }

  // ==================================================
  // 20. ANALYZE SAVED PROJECT
  // ==================================================

  static Future<Map<String, dynamic>> analyzeSavedProject(int projectId) async {
    final response = await _request(
      method: 'POST',
      endpoint: '/projects/$projectId/analyze',
    );

    final result = Map<String, dynamic>.from(response['result'] ?? {});

    if (response['analysis_id'] != null) {
      result['analysis_id'] = response['analysis_id'];
    }

    return result;
  }

  static Future<List<dynamic>> getProjectRiskAnalyses(int projectId) async {
    final response = await _request(
      method: 'GET',
      endpoint: '/projects/$projectId/risk-analyses',
    );

    return List<dynamic>.from(response['history'] ?? []);
  }
}
