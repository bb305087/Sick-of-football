import 'dart:convert';
import 'dart:io';

import '../datasources/api_client.dart';
import '../datasources/secure_storage_service.dart';
import '../models/dashboard_models.dart';
import '../models/profile_photo_model.dart';

class DashboardRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  DashboardRepository({ApiClient? apiClient, SecureStorageService? storage})
    : _apiClient = apiClient ?? ApiClient(),
      _storage = storage ?? SecureStorageService();

  Future<List<EventModel>> fetchEvents() async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.get(
      '/api/v1/events?limit=100',
      accessToken: token,
    );
    final items = response is List
        ? response
        : (response as Map<String, dynamic>)['items'];
    return (items as List<dynamic>)
        .map((item) => EventModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<EventModel> createEvent({
    required String type,
    required String title,
    required DateTime startsAt,
    required DateTime endsAt,
    required String location,
  }) async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.post(
      '/api/v1/events',
      accessToken: token,
      body: {
        'type': type,
        'title': title,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'ends_at': endsAt.toUtc().toIso8601String(),
        if (location.trim().isNotEmpty) 'location': location.trim(),
      },
    );
    return EventModel.fromJson(response as Map<String, dynamic>);
  }

  Future<ProfilePhotoModel?> fetchProfilePhoto() async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.get(
      '/api/v1/users/me/photo',
      accessToken: token,
    );
    if (response is! Map<String, dynamic> || response['content'] == null) {
      return null;
    }
    return ProfilePhotoModel.fromJson(response);
  }

  Future<void> saveProfilePhoto(File photo) async {
    final token = await _requiredAccessToken();
    final bytes = await photo.readAsBytes();
    final contentType = switch (photo.path.toLowerCase().split('.').last) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    await _apiClient.put(
      '/api/v1/users/me/photo',
      accessToken: token,
      body: {'content': base64Encode(bytes), 'content_type': contentType},
    );
  }

  Future<List<TeamMemberModel>> fetchTeamMembers() async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.get(
      '/api/v1/club/members?limit=100',
      accessToken: token,
    );
    final items = response is List
        ? response
        : (response as Map<String, dynamic>)['items'];
    return (items as List<dynamic>)
        .map((item) => TeamMemberModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<InvitationModel> createInvitation({
    int expiresInHours = 72,
    int maxUses = 1,
  }) async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.post(
      '/api/v1/club/invitations',
      accessToken: token,
      body: {'expires_in_hours': expiresInHours, 'max_uses': maxUses},
    );
    return InvitationModel.fromJson(response as Map<String, dynamic>);
  }

  Future<List<TacticModel>> fetchTactics() async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.get(
      '/api/v1/tactics?limit=100',
      accessToken: token,
    );

    final items = response is List
        ? response
        : (response as Map<String, dynamic>)['items'];
    if (items is! List<dynamic>) {
      throw const FormatException('Nieprawidłowy format listy taktyk.');
    }
    return items
        .map((item) => TacticModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<TacticModel> createTactic({
    required String title,
    required String content,
    required bool published,
  }) async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.post(
      '/api/v1/tactics',
      accessToken: token,
      body: {
        'title': title,
        'description': content,
        'formation': '4-3-3',
        'lineup': const [],
      },
    );
    return TacticModel.fromJson(response as Map<String, dynamic>);
  }

  Future<TacticModel> createSquadTactic({
    required String title,
    required String formation,
    required List<Map<String, dynamic>> lineup,
    required bool published,
  }) async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.post(
      '/api/v1/tactics',
      accessToken: token,
      body: {
        'title': title,
        'formation': formation,
        'lineup': lineup,
        'description': 'Skład $formation',
        'published': published,
      },
    );
    return TacticModel.fromJson(response as Map<String, dynamic>);
  }

  Future<TacticModel> updateSquadTactic({
    required String tacticId,
    required int expectedVersion,
    required String title,
    required String formation,
    required List<Map<String, dynamic>> lineup,
    required bool published,
  }) async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.put(
      '/api/v1/tactics/$tacticId',
      accessToken: token,
      body: {
        'title': title,
        'formation': formation,
        'lineup': lineup,
        'description': 'Skład $formation',
        'published': published,
        'expected_version': expectedVersion,
      },
    );
    return TacticModel.fromJson(response as Map<String, dynamic>);
  }

  Future<void> deleteTactic(String tacticId) async {
    final token = await _requiredAccessToken();
    await _apiClient.delete('/api/v1/tactics/$tacticId', accessToken: token);
  }

  Future<List<MedicalReportModel>> fetchMedicalReports() async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.get(
      '/api/v1/medical-reports?limit=100',
      accessToken: token,
    );
    return ((response as Map<String, dynamic>)['items'] as List<dynamic>)
        .map(
          (item) => MedicalReportModel.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<MedicalReportModel> createMedicalReport({
    required String playerId,
    required String diagnosis,
    String? details,
    DateTime? occurredOn,
    DateTime? clearedOn,
  }) async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.post(
      '/api/v1/medical-reports',
      accessToken: token,
      body: {
        'player_id': playerId,
        'diagnosis': diagnosis,
        if (details != null && details.isNotEmpty) 'details': details,
        if (occurredOn != null) 'occurred_on': occurredOn.toIso8601String(),
        if (clearedOn != null) 'cleared_on': clearedOn.toIso8601String(),
      },
    );
    return MedicalReportModel.fromJson(response as Map<String, dynamic>);
  }

  Future<void> deleteMedicalReport(String reportId) async {
    final token = await _requiredAccessToken();
    await _apiClient.delete(
      '/api/v1/medical-reports/$reportId',
      accessToken: token,
    );
  }

  Future<void> setAttendance({
    required String eventId,
    required String status,
    String? reason,
  }) async {
    final token = await _requiredAccessToken();
    final body = <String, dynamic>{'status': status};
    if (reason != null) {
      body['reason'] = reason;
    }
    await _apiClient.put(
      '/api/v1/events/$eventId/availability',
      accessToken: token,
      body: body,
    );
  }

  Future<String?> fetchLeagueUrl() async {
    final token = await _requiredAccessToken();
    final response = await _apiClient.get('/api/v1/club', accessToken: token);
    return (response as Map<String, dynamic>)['league_url'] as String?;
  }

  Future<void> updateLeagueUrl(String? url) async {
    final token = await _requiredAccessToken();
    await _apiClient.patch(
      '/api/v1/club',
      accessToken: token,
      body: {'league_url': url},
    );
  }

  Future<void> registerDevice(String fcmToken, String platform) async {
    final token = await _requiredAccessToken();
    await _apiClient.post(
      '/api/v1/devices',
      accessToken: token,
      body: {'fcm_token': fcmToken, 'platform': platform},
    );
  }

  Future<void> unregisterDevice(String fcmToken) async {
    final token = await _requiredAccessToken();
    await _apiClient.delete(
      '/api/v1/devices/${Uri.encodeComponent(fcmToken)}',
      accessToken: token,
    );
  }

  Future<String> _requiredAccessToken() async {
    final token = await _storage.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const ApiException(401, 'Sesja wygasła. Zaloguj się ponownie.');
    }
    return token;
  }
}
