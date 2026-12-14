import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../domain/facility_application.dart';

class FacilityApplicationAdminFilter {
  const FacilityApplicationAdminFilter({
    this.q,
    this.status,
    this.facilityType,
    this.documentStatus,
    this.region,
    this.city,
    this.page = 1,
    this.limit = 20,
  });

  final String? q;
  final FacilityApplicationStatus? status;
  final String? facilityType;
  final DocumentVerificationStatus? documentStatus;
  final String? region;
  final String? city;
  final int page;
  final int limit;

  Map<String, String> toQuery() {
    final query = <String, String>{'page': '$page', 'limit': '$limit'};
    void add(String key, String? value) {
      if (value != null && value.trim().isNotEmpty) query[key] = value.trim();
    }

    add('q', q);
    if (status != null) {
      query['status'] = facilityApplicationStatusToJson(status!);
    }
    add('facilityType', facilityType);
    if (documentStatus != null) {
      query['documentStatus'] = documentVerificationStatusToJson(
        documentStatus!,
      );
    }
    add('region', region);
    add('city', city);
    return query;
  }
}

abstract class FacilityApplicationGateway {
  Future<FacilityApplication> createApplication({
    required String accessToken,
    required Map<String, Object?> input,
  });

  Future<List<FacilityApplication>> listMine({required String accessToken});

  Future<FacilityApplication> getMine({
    required String accessToken,
    required String applicationId,
  });

  Future<FacilityApplication> updateMine({
    required String accessToken,
    required String applicationId,
    required Map<String, Object?> patch,
  });

  Future<FacilityApplication> submit({
    required String accessToken,
    required String applicationId,
    bool resubmit,
  });

  Future<FacilityApplicationDocument> uploadDocument({
    required String accessToken,
    required String applicationId,
    required FacilityDocumentType documentType,
    required String fileName,
    required String mimeType,
    required List<int> bytes,
  });

  Future<List<FacilityApplicationDocument>> listDocuments({
    required String accessToken,
    required String applicationId,
    bool admin,
    bool currentOnly,
  });

  Future<Uint8List> downloadDocument({
    required String accessToken,
    required String applicationId,
    required String documentId,
    bool admin,
  });

  Future<FacilityApplicationListResult> listForAdmin({
    required String accessToken,
    required FacilityApplicationAdminFilter filter,
  });

  Future<FacilityApplicationStats> getStats({required String accessToken});

  Future<FacilityApplication> getForAdmin({
    required String accessToken,
    required String applicationId,
  });

  Future<FacilityApplication> startReview({
    required String accessToken,
    required String applicationId,
  });

  Future<FacilityApplicationDocument> verifyDocument({
    required String accessToken,
    required String applicationId,
    required String documentId,
    required DocumentVerificationStatus status,
    String? notes,
  });

  Future<FacilityApplication> requestInfo({
    required String accessToken,
    required String applicationId,
    required String message,
    List<String> documentIds,
  });

  Future<FacilityApplication> reject({
    required String accessToken,
    required String applicationId,
    required String reason,
  });

  Future<FacilityApplicationApprovalResult> approve({
    required String accessToken,
    required String applicationId,
  });

  Future<List<FacilityInvitation>> listInvitations({
    required String accessToken,
    required String applicationId,
  });

  Future<({FacilityInvitation invitation, String invitationToken})>
  resendInvitation({
    required String accessToken,
    required String applicationId,
  });

  Future<void> revokeInvitation({
    required String accessToken,
    required String applicationId,
    required String invitationId,
  });

  Future<List<FacilityApplicationAuditEntry>> listAudit({
    required String accessToken,
    String? applicationId,
    int limit,
  });

  Future<FacilityInvitationPreview> verifyInvitationToken({
    required String token,
  });

  Future<FacilityInvitationAcceptResult> acceptInvitation({
    String? accessToken,
    required String token,
    String? fullName,
    String? title,
    String? phone,
    String? password,
  });
}

class FacilityApplicationApiClient implements FacilityApplicationGateway {
  FacilityApplicationApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  Map<String, String> _headers(String accessToken) => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $accessToken',
  };

  Map<String, dynamic> _decode(http.Response res, String fallback) {
    final decoded = jsonDecode(res.body);
    final data = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? fallback);
    }
    return data;
  }

  @override
  Future<FacilityApplication> createApplication({
    required String accessToken,
    required Map<String, Object?> input,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/facility-applications'),
      headers: _headers(accessToken),
      body: jsonEncode(input),
    );
    return FacilityApplication.fromJson(
      _decode(res, 'Could not create the facility application.'),
    );
  }

  @override
  Future<List<FacilityApplication>> listMine({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/facility-applications'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = _decode(res, 'Could not load your applications.');
    final items = (data['items'] as List<dynamic>? ?? const []);
    return items
        .map((e) => FacilityApplication.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<FacilityApplication> getMine({
    required String accessToken,
    required String applicationId,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/facility-applications/$applicationId'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    return FacilityApplication.fromJson(
      _decode(res, 'Could not load the application.'),
    );
  }

  @override
  Future<FacilityApplication> updateMine({
    required String accessToken,
    required String applicationId,
    required Map<String, Object?> patch,
  }) async {
    final res = await _client.patch(
      Uri.parse('$_baseUrl/facility-applications/$applicationId'),
      headers: _headers(accessToken),
      body: jsonEncode(patch),
    );
    return FacilityApplication.fromJson(
      _decode(res, 'Could not save the application.'),
    );
  }

  @override
  Future<FacilityApplication> submit({
    required String accessToken,
    required String applicationId,
    bool resubmit = false,
  }) async {
    final res = await _client.post(
      Uri.parse(
        '$_baseUrl/facility-applications/$applicationId/${resubmit ? 'resubmit' : 'submit'}',
      ),
      headers: _headers(accessToken),
      body: '{}',
    );
    return FacilityApplication.fromJson(
      _decode(res, 'Could not submit the application.'),
    );
  }

  @override
  Future<FacilityApplicationDocument> uploadDocument({
    required String accessToken,
    required String applicationId,
    required FacilityDocumentType documentType,
    required String fileName,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/facility-applications/$applicationId/documents'),
      headers: _headers(accessToken),
      body: jsonEncode({
        'documentType': facilityDocumentTypeToJson(documentType),
        'fileName': fileName,
        'mimeType': mimeType,
        'dataBase64': base64Encode(bytes),
      }),
    );
    return FacilityApplicationDocument.fromJson(
      _decode(res, 'Could not upload the document.'),
    );
  }

  String _documentsPath(String applicationId, bool admin) => admin
      ? '$_baseUrl/admin/facility-applications/$applicationId/documents'
      : '$_baseUrl/facility-applications/$applicationId/documents';

  @override
  Future<List<FacilityApplicationDocument>> listDocuments({
    required String accessToken,
    required String applicationId,
    bool admin = false,
    bool currentOnly = true,
  }) async {
    final res = await _client.get(
      Uri.parse(
        '${_documentsPath(applicationId, admin)}?currentOnly=$currentOnly',
      ),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = _decode(res, 'Could not load documents.');
    final items = (data['items'] as List<dynamic>? ?? const []);
    return items
        .map(
          (e) =>
              FacilityApplicationDocument.fromJson(e as Map<String, dynamic>),
        )
        .toList();
  }

  @override
  Future<Uint8List> downloadDocument({
    required String accessToken,
    required String applicationId,
    required String documentId,
    bool admin = false,
  }) async {
    final res = await _client.get(
      Uri.parse('${_documentsPath(applicationId, admin)}/$documentId/download'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      var message = 'Could not download the document.';
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['error'] is String) {
          message = decoded['error'] as String;
        }
      } catch (_) {}
      throw Exception(message);
    }
    return res.bodyBytes;
  }

  @override
  Future<FacilityApplicationListResult> listForAdmin({
    required String accessToken,
    required FacilityApplicationAdminFilter filter,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/admin/facility-applications')
          .replace(queryParameters: filter.toQuery()),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = _decode(res, 'Could not load applications.');
    final items = (data['items'] as List<dynamic>? ?? const []);
    return FacilityApplicationListResult(
      items: items
          .map((e) => FacilityApplication.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: data['total'] == null
          ? items.length
          : (data['total'] as num).toInt(),
    );
  }

  @override
  Future<FacilityApplicationStats> getStats({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/admin/facility-applications/stats'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    return FacilityApplicationStats.fromJson(
      _decode(res, 'Could not load application statistics.'),
    );
  }

  @override
  Future<FacilityApplication> getForAdmin({
    required String accessToken,
    required String applicationId,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/admin/facility-applications/$applicationId'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    return FacilityApplication.fromJson(
      _decode(res, 'Could not load the application.'),
    );
  }

  @override
  Future<FacilityApplication> startReview({
    required String accessToken,
    required String applicationId,
  }) async {
    final res = await _client.post(
      Uri.parse(
        '$_baseUrl/admin/facility-applications/$applicationId/start-review',
      ),
      headers: _headers(accessToken),
      body: '{}',
    );
    return FacilityApplication.fromJson(
      _decode(res, 'Could not start the review.'),
    );
  }

  @override
  Future<FacilityApplicationDocument> verifyDocument({
    required String accessToken,
    required String applicationId,
    required String documentId,
    required DocumentVerificationStatus status,
    String? notes,
  }) async {
    final res = await _client.patch(
      Uri.parse(
        '$_baseUrl/admin/facility-applications/$applicationId/documents/$documentId/verification',
      ),
      headers: _headers(accessToken),
      body: jsonEncode({
        'status': documentVerificationStatusToJson(status),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      }),
    );
    return FacilityApplicationDocument.fromJson(
      _decode(res, 'Could not record the verification decision.'),
    );
  }

  @override
  Future<FacilityApplication> requestInfo({
    required String accessToken,
    required String applicationId,
    required String message,
    List<String> documentIds = const [],
  }) async {
    final res = await _client.post(
      Uri.parse(
        '$_baseUrl/admin/facility-applications/$applicationId/request-info',
      ),
      headers: _headers(accessToken),
      body: jsonEncode({
        'message': message,
        if (documentIds.isNotEmpty) 'documentIds': documentIds,
      }),
    );
    return FacilityApplication.fromJson(
      _decode(res, 'Could not request additional information.'),
    );
  }

  @override
  Future<FacilityApplication> reject({
    required String accessToken,
    required String applicationId,
    required String reason,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/admin/facility-applications/$applicationId/reject'),
      headers: _headers(accessToken),
      body: jsonEncode({'reason': reason}),
    );
    return FacilityApplication.fromJson(
      _decode(res, 'Could not reject the application.'),
    );
  }

  @override
  Future<FacilityApplicationApprovalResult> approve({
    required String accessToken,
    required String applicationId,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/admin/facility-applications/$applicationId/approve'),
      headers: _headers(accessToken),
      body: '{}',
    );
    final data = _decode(res, 'Could not approve the application.');
    return FacilityApplicationApprovalResult(
      facilityId: data['facilityId']?.toString() ?? '',
      invitationId: data['invitationId']?.toString() ?? '',
      invitedEmail: data['invitedEmail']?.toString() ?? '',
      invitationToken: data['invitationToken']?.toString() ?? '',
      invitationExpiresAt: data['invitationExpiresAt'] == null
          ? null
          : DateTime.tryParse(data['invitationExpiresAt'].toString()),
    );
  }

  @override
  Future<List<FacilityInvitation>> listInvitations({
    required String accessToken,
    required String applicationId,
  }) async {
    final res = await _client.get(
      Uri.parse(
        '$_baseUrl/admin/facility-applications/$applicationId/invitations',
      ),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = _decode(res, 'Could not load invitations.');
    final items = (data['items'] as List<dynamic>? ?? const []);
    return items
        .map((e) => FacilityInvitation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<({FacilityInvitation invitation, String invitationToken})>
  resendInvitation({
    required String accessToken,
    required String applicationId,
  }) async {
    final res = await _client.post(
      Uri.parse(
        '$_baseUrl/admin/facility-applications/$applicationId/invitations/resend',
      ),
      headers: _headers(accessToken),
      body: '{}',
    );
    final data = _decode(res, 'Could not resend the invitation.');
    final invitationJson = data['invitation'] as Map<String, dynamic>?;
    return (
      invitation: FacilityInvitation.fromJson(invitationJson ?? const {}),
      invitationToken: data['invitationToken']?.toString() ?? '',
    );
  }

  @override
  Future<void> revokeInvitation({
    required String accessToken,
    required String applicationId,
    required String invitationId,
  }) async {
    final res = await _client.post(
      Uri.parse(
        '$_baseUrl/admin/facility-applications/$applicationId/invitations/$invitationId/revoke',
      ),
      headers: _headers(accessToken),
      body: '{}',
    );
    _decode(res, 'Could not revoke the invitation.');
  }

  @override
  Future<List<FacilityApplicationAuditEntry>> listAudit({
    required String accessToken,
    String? applicationId,
    int limit = 50,
  }) async {
    final query = <String, String>{'limit': '$limit'};
    if (applicationId != null) query['applicationId'] = applicationId;
    final res = await _client.get(
      Uri.parse('$_baseUrl/admin/facility-applications/audit')
          .replace(queryParameters: query),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = _decode(res, 'Could not load the audit history.');
    final items = (data['items'] as List<dynamic>? ?? const []);
    return items
        .map(
          (e) =>
              FacilityApplicationAuditEntry.fromJson(e as Map<String, dynamic>),
        )
        .toList();
  }

  @override
  Future<FacilityInvitationPreview> verifyInvitationToken({
    required String token,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/facility-applications/invitations/verify'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'token': token}),
    );
    final data = _decode(res, 'This invitation is not valid.');
    return FacilityInvitationPreview(
      invitationId: data['invitationId']?.toString() ?? '',
      facilityId: data['facilityId']?.toString() ?? '',
      invitedEmail: data['invitedEmail']?.toString() ?? '',
      expiresAt: data['expiresAt'] == null
          ? null
          : DateTime.tryParse(data['expiresAt'].toString()),
    );
  }

  @override
  Future<FacilityInvitationAcceptResult> acceptInvitation({
    String? accessToken,
    required String token,
    String? fullName,
    String? title,
    String? phone,
    String? password,
  }) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (accessToken != null) headers['Authorization'] = 'Bearer $accessToken';
    final res = await _client.post(
      Uri.parse('$_baseUrl/facility-applications/invitations/accept'),
      headers: headers,
      body: jsonEncode({
        'token': token,
        'fullName': ?fullName,
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
        'phone': ?phone,
        'password': ?password,
      }),
    );
    final data = _decode(res, 'Could not accept the invitation.');
    return FacilityInvitationAcceptResult(
      userId: data['userId']?.toString() ?? '',
      facilityId: data['facilityId']?.toString() ?? '',
      accessToken: data['accessToken']?.toString(),
      refreshToken: data['refreshToken']?.toString(),
    );
  }
}
