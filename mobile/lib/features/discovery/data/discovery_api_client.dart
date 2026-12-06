import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../domain/discovery_models.dart';

abstract class DiscoveryGateway {
  Future<List<FacilitySummary>> listFacilities({String? query});
  Future<List<DoctorSummary>> listDoctors({String? facilityId, String? query});
}

class DiscoveryApiClient implements DiscoveryGateway {
  DiscoveryApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<List<FacilitySummary>> listFacilities({String? query}) async {
    final uri = Uri.parse('$_baseUrl/facilities').replace(
      queryParameters: {
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    final res = await _client.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Could not load facilities.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(FacilitySummary.fromJson).toList();
  }

  @override
  Future<List<DoctorSummary>> listDoctors({
    String? facilityId,
    String? query,
  }) async {
    final uri = Uri.parse('$_baseUrl/doctors').replace(
      queryParameters: {
        'facilityId': ?facilityId,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    final res = await _client.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Could not load doctors.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(DoctorSummary.fromJson).toList();
  }
}
