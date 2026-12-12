import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/config/api_config.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';

void main() {
  group('ApiConfig.resolveAssetUrl', () {
    test('resolves server-relative upload paths against the API origin', () {
      final resolved = ApiConfig.resolveAssetUrl(
        '/uploads/facilities/sphmmc-cover.jpg',
      );

      final uri = Uri.parse(resolved);
      expect(uri.hasScheme, isTrue);
      expect(uri.path, '/uploads/facilities/sphmmc-cover.jpg');
      expect(uri.path, isNot(contains('/api/v1')));
    });

    test('adds a leading slash when one is missing', () {
      final resolved = ApiConfig.resolveAssetUrl(
        'uploads/facilities/kadisco-logo.png',
      );

      expect(Uri.parse(resolved).path, '/uploads/facilities/kadisco-logo.png');
    });

    test('returns absolute URLs and data URIs unchanged', () {
      expect(
        ApiConfig.resolveAssetUrl('https://example.com/logo.png'),
        'https://example.com/logo.png',
      );
      expect(
        ApiConfig.resolveAssetUrl('data:image/png;base64,abc'),
        'data:image/png;base64,abc',
      );
    });

    test('returns an empty string for null or blank input', () {
      expect(ApiConfig.resolveAssetUrl(null), '');
      expect(ApiConfig.resolveAssetUrl('   '), '');
    });
  });

  group('FacilitySummary image fields', () {
    test('parses logoUrl and coverImageUrl from JSON', () {
      final facility = FacilitySummary.fromJson({
        'facilityId': 'fac-1',
        'name': 'Landmark General Hospital',
        'facilityType': 'General Hospital',
        'city': 'Addis Ababa',
        'address': 'Mexico Square to Kerra',
        'logoUrl': '/uploads/facilities/landmark-logo.jpg',
        'coverImageUrl': '/uploads/facilities/landmark-cover.jpg',
      });

      expect(facility.logoUrl, '/uploads/facilities/landmark-logo.jpg');
      expect(facility.coverImageUrl, '/uploads/facilities/landmark-cover.jpg');
    });

    test('leaves image fields null when absent', () {
      final facility = FacilitySummary.fromJson({
        'facilityId': 'fac-2',
        'name': 'Black Lion Specialized Hospital',
        'facilityType': 'Public Referral Hospital',
        'city': 'Addis Ababa',
        'address': 'Churchill Ave, Addis Ababa',
      });

      expect(facility.logoUrl, isNull);
      expect(facility.coverImageUrl, isNull);
    });
  });
}
