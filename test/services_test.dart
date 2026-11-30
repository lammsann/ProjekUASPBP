import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:projekuaspbp/models/app_notification.dart';
import 'package:projekuaspbp/models/food_item.dart';
import 'package:projekuaspbp/models/saved_location.dart';
import 'package:projekuaspbp/services/api_client.dart';
import 'package:projekuaspbp/services/local_repository.dart';
import 'package:projekuaspbp/services/nominatim_service.dart';
import 'package:projekuaspbp/services/remote_repository.dart';
import 'package:projekuaspbp/services/session_storage.dart';
import 'package:projekuaspbp/state/app_state.dart';

void main() {
  group('URL, Coordinate, Distance, and Geo Utilities', () {
    test('normalizePhotoUrl validates http/https and converts Google Drive URLs', () {
      expect(normalizePhotoUrl(null), isNull);
      expect(normalizePhotoUrl(''), isNull);
      expect(normalizePhotoUrl('ftp://example.com/a.jpg'), isNull);
      expect(normalizePhotoUrl('javascript:alert(1)'), isNull);
      expect(
        normalizePhotoUrl('https://example.com/photo.jpg'),
        'https://example.com/photo.jpg',
      );
      expect(
        normalizePhotoUrl(
          'https://drive.google.com/file/d/1AbCdEf_234/view?usp=sharing',
        ),
        'https://drive.google.com/thumbnail?id=1AbCdEf_234&sz=w1000',
      );
      expect(
        normalizePhotoUrl('https://drive.google.com/open?id=xyz_987'),
        'https://drive.google.com/thumbnail?id=xyz_987&sz=w1000',
      );
      expect(
        normalizePhotoUrl('https://drive.google.com/uc?id=uc_555&export=view'),
        'https://drive.google.com/thumbnail?id=uc_555&sz=w1000',
      );
    });

    test('publicCoordinates rounds half-up to 3 decimals', () {
      expect(publicCoordinates(-6.361234, 106.821234), (-6.361, 106.821));
      expect(publicCoordinates(-6.361500, 106.821500), (-6.362, 106.822));
      expect(publicCoordinates(-6.361499, 106.821499), (-6.361, 106.821));
    });

    test('distanceKm and formatDistance match Django Location/SharedPost services', () {
      final km = distanceKm(-6.361, 106.821, -6.368, 106.813);
      expect(km, greaterThan(1.0));
      expect(km, lessThan(1.5));

      expect(formatDistance(0.35), '350 m');
      expect(formatDistance(1.24), '1,2 km');
      expect(formatDistance(0.0), '0 m');
    });

    test('MapPinCluster groups pins sharing identical 3-decimal coords', () {
      const pins = <MapPin>[
        MapPin(
          id: '1',
          title: 'Item A',
          category: 'GRAIN',
          description: 'Desc A panjang',
          areaName: 'Beji',
          latitude: -6.361234,
          longitude: 106.821234,
        ),
        MapPin(
          id: '2',
          title: 'Item B',
          category: 'FRUIT',
          description: 'Desc B panjang',
          areaName: 'Beji',
          latitude: -6.361410,
          longitude: 106.821180,
        ),
        MapPin(
          id: '3',
          title: 'Item C',
          category: 'VEGETABLE',
          description: 'Desc C panjang',
          areaName: 'Kukusan',
          latitude: -6.368200,
          longitude: 106.813400,
        ),
      ];
      final clusters = MapPinCluster.groupPins(pins);
      expect(clusters.length, 2);
      expect(clusters.first.count, 2);
      expect(clusters.last.count, 1);
    });
  });

  group('NominatimService', () {
    test('pickAreaName follows exact AREA_KEYS priority', () {
      expect(
        NominatimService.pickAreaName(
          <String, dynamic>{
            'state': 'Jawa Barat',
            'city': 'Kota Depok',
            'village': 'Kukusan',
            'suburb': 'Beji',
          },
          'Fallback',
        ),
        'Beji',
      );
      expect(
        NominatimService.pickAreaName(
          <String, dynamic>{'city_district': 'Beji', 'city': 'Kota Depok'},
          'Fallback',
        ),
        'Beji',
      );
      expect(
        NominatimService.pickAreaName(<String, dynamic>{}, 'Fallback'),
        'Fallback',
      );
    });

    test('search parses Nominatim JSON, caches results, and guards rate limit', () async {
      var callCount = 0;
      var currentTime = DateTime(2026, 10, 30, 10, 0, 0);
      final mockClient = MockClient((request) async {
        callCount += 1;
        expect(request.url.host, 'nominatim.openstreetmap.org');
        expect(request.url.queryParameters['countrycodes'], 'id');
        expect(request.url.queryParameters['format'], 'jsonv2');
        expect(request.headers['User-Agent'], contains('TitikLapar/1.0'));
        return http.Response(
          jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'lat': '-6.367410',
              'lon': '106.814220',
              'display_name': 'Kukusan, Beji, Depok, Jawa Barat',
              'address': <String, dynamic>{
                'village': 'Kukusan',
                'city': 'Kota Depok',
              },
            },
          ]),
          200,
        );
      });

      final service = NominatimService(
        client: mockClient,
        nowProvider: () => currentTime,
      );

      await expectLater(
        () => service.search('ab'),
        throwsA(isA<GeocodingException>()),
      );

      final first = await service.search('Kukusan Depok');
      expect(first.length, 1);
      expect(first.first.areaName, 'Kukusan');
      expect(first.first.latitude, closeTo(-6.36741, 0.00001));
      expect(callCount, 1);

      // Cached result should not hit network even immediately.
      final cached = await service.search('kukusan depok');
      expect(cached.length, 1);
      expect(callCount, 1);

      // Different query within 1s triggers rate guard.
      await expectLater(
        () => service.search('Beji Depok'),
        throwsA(isA<GeocodingException>()),
      );

      // After 1s rate limit passes, request succeeds.
      currentTime = currentTime.add(const Duration(seconds: 2));
      final second = await service.search('Beji Depok');
      expect(second.length, 1);
      expect(callCount, 2);
    });
  });

  group('RemoteTitikLaparRepository (DRF API Contract)', () {
    test('covers all DRF endpoints with trailing slashes, Token auth, and pagination', () async {
      final recordedRequests = <String>[];
      String? activeToken;

      final mockClient = MockClient((request) async {
        final path = request.url.path;
        expect(path.endsWith('/'), isTrue, reason: 'Trailing slash required on $path');
        recordedRequests.add('${request.method} $path');

        if (path == '/api/auth/register/' || path == '/api/auth/login/') {
          expect(request.headers.containsKey('Authorization'), isFalse);
        } else {
          expect(request.headers['Authorization'], 'Token test-token-123');
        }

        if (request.method == 'POST' && path == '/api/auth/register/') {
          return http.Response(
            jsonEncode(<String, dynamic>{'id': 7, 'username': 'baru'}),
            201,
          );
        }
        if (request.method == 'POST' && path == '/api/auth/login/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'token': 'test-token-123',
              'user_id': 7,
              'username': 'baru',
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/auth/logout/') {
          return http.Response('', 204);
        }
        if (request.method == 'GET' && path == '/api/profile/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'username': 'baru',
              'email': 'baru@example.com',
              'whatsapp_number': '6281234567890',
              'line_id': 'baru_line',
              'default_location': 1,
            }),
            200,
          );
        }
        if (request.method == 'PATCH' && path == '/api/profile/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'username': 'baru',
              'email': 'baru2@example.com',
              'whatsapp_number': '6281234567890',
              'line_id': 'baru_line2',
              'default_location': 1,
            }),
            200,
          );
        }
        if (request.method == 'DELETE' && path == '/api/profile/') {
          return http.Response('', 204);
        }
        if (request.method == 'GET' && path == '/api/contacts/2/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'username': 'rani_p',
              'whatsapp_number': '6281322004110',
              'line_id': 'rani_line',
            }),
            200,
          );
        }
        if (request.method == 'GET' && path == '/api/foods/') {
          final page = request.url.queryParameters['page'] ?? '1';
          if (page == '1') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'count': 2,
                'next': 'https://example.test/api/foods/?page=2',
                'previous': null,
                'results': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 1,
                    'owner': 7,
                    'name': 'Apel',
                    'category': 'FRUIT',
                    'purchase_date': '2026-11-18',
                    'expiration_date': '2026-11-25',
                    'status': 'STORED',
                    'image_url': '',
                    'created_at': '2026-11-18T10:00:00Z',
                    'updated_at': '2026-11-18T10:00:00Z',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'count': 2,
              'next': null,
              'previous': 'https://example.test/api/foods/?page=1',
              'results': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 2,
                  'owner': 7,
                  'name': 'Bayam',
                  'category': 'VEGETABLE',
                  'purchase_date': '2026-11-18',
                  'expiration_date': '2026-11-20',
                  'status': 'STORED',
                  'image_url': '',
                  'created_at': '2026-11-18T10:00:00Z',
                  'updated_at': '2026-11-18T10:00:00Z',
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/foods/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 3,
              'owner': 7,
              'name': 'Roti',
              'category': 'GRAIN',
              'purchase_date': '2026-11-18',
              'expiration_date': '2026-11-22',
              'status': 'STORED',
              'image_url': '',
              'created_at': '2026-11-18T10:00:00Z',
              'updated_at': '2026-11-18T10:00:00Z',
            }),
            201,
          );
        }
        if (request.method == 'PUT' && path == '/api/foods/3/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 3,
              'owner': 7,
              'name': 'Roti Gandum',
              'category': 'GRAIN',
              'purchase_date': '2026-11-18',
              'expiration_date': '2026-11-23',
              'status': 'STORED',
              'image_url': '',
              'created_at': '2026-11-18T10:00:00Z',
              'updated_at': '2026-11-18T11:00:00Z',
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/foods/3/status/') {
          return http.Response(
            jsonEncode(<String, dynamic>{'message': 'Status makanan berhasil diperbarui.'}),
            200,
          );
        }
        if (request.method == 'GET' && path == '/api/foods/3/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 3,
              'owner': 7,
              'name': 'Roti Gandum',
              'category': 'GRAIN',
              'purchase_date': '2026-11-18',
              'expiration_date': '2026-11-23',
              'status': 'CONSUMED',
              'image_url': '',
              'created_at': '2026-11-18T10:00:00Z',
              'updated_at': '2026-11-18T11:00:00Z',
            }),
            200,
          );
        }
        if (request.method == 'DELETE' && path == '/api/foods/3/') {
          return http.Response('', 204);
        }
        if (request.method == 'GET' && path == '/api/locations/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'count': 1,
              'next': null,
              'previous': null,
              'results': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 1,
                  'owner': 7,
                  'area_name': 'Beji',
                  'latitude': '-6.361234',
                  'longitude': '106.821234',
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/locations/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 2,
              'owner': 7,
              'area_name': 'Kukusan',
              'latitude': '-6.367410',
              'longitude': '106.814220',
            }),
            201,
          );
        }
        if (request.method == 'PUT' && path == '/api/locations/2/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 2,
              'owner': 7,
              'area_name': 'Kukusan Baru',
              'latitude': '-6.367410',
              'longitude': '106.814220',
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/locations/2/set_default/') {
          return http.Response(
            jsonEncode(<String, dynamic>{'default_location': 2}),
            200,
          );
        }
        if (request.method == 'DELETE' && path == '/api/locations/2/') {
          return http.Response('', 204);
        }
        if (request.method == 'GET' && path == '/api/locations/pins/') {
          return http.Response(
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{
                'id': 10,
                'title': 'Roti Gandum',
                'category': 'Grain',
                'description': 'Ambil di gerbang utama sebelum sore.',
                'photo_url': 'https://drive.google.com/thumbnail?id=abc&sz=w1000',
                'area_name': 'Beji',
                'latitude': '-6.361',
                'longitude': '106.821',
                'distance_km': 0.25,
                'detail_url': '/berbagi/10/',
              },
            ]),
            200,
          );
        }
        if (request.method == 'GET' && path == '/api/posts/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'count': 1,
              'next': null,
              'previous': null,
              'results': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 10,
                  'food_item': 3,
                  'food_name': 'Roti Gandum',
                  'expiration_date': '2026-11-23',
                  'owner': 7,
                  'location': 1,
                  'area_name': 'Beji',
                  'description': 'Ambil di gerbang utama sebelum sore.',
                  'is_active': true,
                  'created_at': '2026-11-18T10:00:00Z',
                  'updated_at': '2026-11-18T10:00:00Z',
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/posts/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 11,
              'food_item': 3,
              'food_name': 'Roti Gandum',
              'expiration_date': '2026-11-23',
              'owner': 7,
              'location': 1,
              'area_name': 'Beji',
              'description': 'Ambil di gerbang utama sebelum sore.',
              'is_active': true,
              'created_at': '2026-11-18T10:00:00Z',
              'updated_at': '2026-11-18T10:00:00Z',
            }),
            201,
          );
        }
        if (request.method == 'PATCH' && path == '/api/posts/11/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 11,
              'food_item': 3,
              'food_name': 'Roti Gandum',
              'expiration_date': '2026-11-23',
              'owner': 7,
              'location': 1,
              'area_name': 'Beji',
              'description': 'Ambil di pos satpam sebelum malam.',
              'is_active': true,
              'created_at': '2026-11-18T10:00:00Z',
              'updated_at': '2026-11-18T11:00:00Z',
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/posts/11/complete/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 11,
              'food_item': 3,
              'food_name': 'Roti Gandum',
              'expiration_date': '2026-11-23',
              'owner': 7,
              'location': 1,
              'area_name': 'Beji',
              'description': 'Ambil di pos satpam sebelum malam.',
              'is_active': false,
              'created_at': '2026-11-18T10:00:00Z',
              'updated_at': '2026-11-18T12:00:00Z',
            }),
            200,
          );
        }
        if (request.method == 'DELETE' && path == '/api/posts/11/') {
          return http.Response('', 204);
        }
        if (request.method == 'GET' && path == '/api/notifications/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'count': 1,
              'next': null,
              'previous': null,
              'results': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 50,
                  'food_item': 3,
                  'title': 'Pengingat H-3: Roti Gandum',
                  'message': 'Diperkirakan kedaluwarsa 3 hari lagi.',
                  'is_read': false,
                  'created_at': '2026-11-20T09:00:00Z',
                  'reminder_days': 3,
                  'expiry_date': '2026-11-23',
                  'email_status': 'SENT',
                  'email_sent_at': '2026-11-20T09:01:00Z',
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/notifications/50/read/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'id': 50,
              'food_item': 3,
              'title': 'Pengingat H-3: Roti Gandum',
              'message': 'Diperkirakan kedaluwarsa 3 hari lagi.',
              'is_read': true,
              'created_at': '2026-11-20T09:00:00Z',
              'reminder_days': 3,
              'expiry_date': '2026-11-23',
              'email_status': 'SENT',
              'email_sent_at': '2026-11-20T09:01:00Z',
            }),
            200,
          );
        }
        if (request.method == 'POST' && path == '/api/notifications/refresh/') {
          return http.Response(
            jsonEncode(<String, dynamic>{'checked': 2, 'created': 1}),
            200,
          );
        }
        return http.Response('Not found: $path', 404);
      });

      final client = TitikApiClient(
        client: mockClient,
        baseUrlProvider: () => 'https://example.test/',
        tokenProvider: () => activeToken,
      );
      final repo = RemoteTitikLaparRepository(
        apiClient: client,
        currentUserIdProvider: () => 7,
      );

      final reg = await repo.register(
        username: 'baru',
        email: 'baru@example.com',
        password1: 'PasswordKuat!273',
        password2: 'PasswordKuat!273',
      );
      expect(reg.userId, 7);

      final login = await repo.login(
        username: 'baru',
        password: 'PasswordKuat!273',
      );
      activeToken = login.token;
      expect(login.token, 'test-token-123');

      final profile = await repo.getProfile();
      expect(profile.email, 'baru@example.com');
      final updatedProfile = await repo.updateProfile(
        email: 'baru2@example.com',
        whatsappNumber: '6281234567890',
        lineId: 'baru_line2',
        defaultLocationId: '1',
      );
      expect(updatedProfile.lineId, 'baru_line2');

      final contact = await repo.getDonorContact(2);
      expect(contact.whatsappUrl, 'https://wa.me/6281322004110');

      final foods = await repo.listFoods();
      expect(foods.length, 2); // Paginated across 2 pages!
      final createdFood = await repo.createFood(
        name: 'Roti',
        category: FoodCategory.grain,
      );
      expect(createdFood.id, '3');
      final updatedFood = await repo.updateFood(
        '3',
        name: 'Roti Gandum',
        category: FoodCategory.grain,
        purchaseDate: DateTime(2026, 11, 18),
        expirationDate: DateTime(2026, 11, 23),
      );
      expect(updatedFood.name, 'Roti Gandum');
      final statusFood = await repo.changeFoodStatus('3', FoodStatus.consumed);
      expect(statusFood.status, FoodStatus.consumed);
      await repo.deleteFood('3');

      final locs = await repo.listLocations();
      expect(locs.length, 1);
      final createdLoc = await repo.createLocation(
        areaName: 'Kukusan',
        latitude: -6.367410,
        longitude: 106.814220,
      );
      expect(createdLoc.id, '2');
      await repo.updateLocation(
        '2',
        areaName: 'Kukusan Baru',
        latitude: -6.367410,
        longitude: 106.814220,
      );
      expect(await repo.setDefaultLocation('2'), '2');
      await repo.deleteLocation('2');

      final pins = await repo.getMapPins();
      expect(pins.length, 1);
      expect(pins.first.distanceKm, 0.25);

      final posts = await repo.listPosts();
      expect(posts.length, 1);
      expect(posts.first.category, FoodCategory.grain);
      expect(posts.first.distanceKm, 0.25);
      final createdPost = await repo.createPost(
        foodItemId: '3',
        locationId: '1',
        description: 'Ambil di gerbang utama sebelum sore.',
      );
      expect(createdPost.id, '11');
      await repo.updatePost(
        '11',
        locationId: '1',
        description: 'Ambil di pos satpam sebelum malam.',
      );
      final completed = await repo.completePost('11');
      expect(completed.isActive, isFalse);
      await repo.deletePost('11');

      final notifs = await repo.listNotifications();
      expect(notifs.length, 1);
      expect(notifs.first.emailStatus, EmailStatus.sent);
      final readNotif = await repo.markNotificationRead('50');
      expect(readNotif.isRead, isTrue);
      final refreshed = await repo.refreshNotifications();
      expect(refreshed.created, 1);

      await repo.logout();
      await repo.deleteAccount(password: 'PasswordKuat!273', confirm: true);

      expect(recordedRequests, contains('POST /api/auth/register/'));
      expect(recordedRequests, contains('POST /api/auth/login/'));
      expect(recordedRequests, contains('POST /api/auth/logout/'));
      expect(recordedRequests, contains('DELETE /api/profile/'));
      expect(recordedRequests, contains('GET /api/locations/pins/'));
    });

    test('TitikApiClient parses 400, 401, 409, and 429 Retry-After errors cleanly', () async {
      final mockClient = MockClient((request) async {
        return switch (request.url.path) {
          '/api/foods/' => http.Response(
              jsonEncode(<String, dynamic>{
                'expiration_date': <String>['Tanggal kedaluwarsa tidak valid.'],
              }),
              400,
            ),
          '/api/profile/' => http.Response(
              jsonEncode(<String, dynamic>{'detail': 'Invalid token.'}),
              401,
            ),
          '/api/locations/1/' => http.Response(
              jsonEncode(<String, dynamic>{
                'detail': 'Lokasi masih dipakai di penawaran.',
              }),
              409,
            ),
          '/api/posts/' => http.Response(
              jsonEncode(<String, dynamic>{
                'detail': 'Request was throttled. Expected available in 42 seconds.',
              }),
              429,
              headers: <String, String>{'retry-after': '42'},
            ),
          _ => http.Response('', 404),
        };
      });

      final client = TitikApiClient(
        client: mockClient,
        baseUrlProvider: () => 'https://example.test',
        tokenProvider: () => 'abc',
      );
      final repo = RemoteTitikLaparRepository(apiClient: client);

      await expectLater(
        () => repo.createFood(name: 'Test', category: FoodCategory.other),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.fieldErrors['expiration_date'], 'fieldErrors', isNotEmpty),
        ),
      );
      await expectLater(
        () => repo.getProfile(),
        throwsA(isA<ApiException>().having((e) => e.isUnauthorized, '401', isTrue)),
      );
      await expectLater(
        () => repo.deleteLocation('1'),
        throwsA(isA<ApiException>().having((e) => e.isConflict, '409', isTrue)),
      );
      await expectLater(
        () => repo.createPost(
          foodItemId: '1',
          locationId: '1',
          description: 'Ambil di pos depan ya',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isRateLimited, '429', isTrue)
              .having((e) => e.retryAfterSeconds, 'retryAfter', 42),
        ),
      );
    });
  });

  group('LocalTitikLaparRepository (Django Business Rule Parity)', () {
    test('enforces food/offer status sync, expired editing, and cascade/SET_NULL', () async {
      final fixedNow = DateTime(2026, 10, 30, 10, 0);
      final repo = LocalTitikLaparRepository(clock: () => fixedNow);

      // OFFERED requires active SharedPost & non-expired food -> 409 otherwise.
      await expectLater(
        () => repo.changeFoodStatus('1', FoodStatus.offered),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
      );

      // Create post requires >= 10 char trimmed description.
      await expectLater(
        () => repo.createPost(
          foodItemId: '1',
          locationId: '2',
          description: '   pendek   ',
        ),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
      );

      // Valid post sets food status to OFFERED and rejects duplicate active post.
      final post = await repo.createPost(
        foodItemId: '1',
        locationId: '2',
        description: 'Ambil di depan kos Kukusan sore ini.',
      );
      expect((await repo.listFoods()).firstWhere((f) => f.id == '1').status, FoodStatus.offered);

      await expectLater(
        () => repo.createPost(
          foodItemId: '1',
          locationId: '2',
          description: 'Duplikat penawaran untuk makanan sama.',
        ),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
      );

      // Editing food to expired closes active post & reverts OFFERED -> STORED.
      await repo.updateFood(
        '1',
        name: 'Bayam segar',
        category: FoodCategory.vegetable,
        purchaseDate: DateTime(2026, 10, 28),
        expirationDate: DateTime(2026, 10, 29),
      );
      expect((await repo.listFoods()).firstWhere((f) => f.id == '1').status, FoodStatus.stored);
      expect((await repo.listPosts()).any((p) => p.id == post.id), isFalse);

      // Deleting food cascades posts and sets notification foodItemId = null (SET_NULL).
      await repo.deleteFood('1');
      final notifsAfterDelete = await repo.listNotifications();
      final bayamNotif = notifsAfterDelete.firstWhere((n) => n.foodName == 'Bayam segar');
      expect(bayamNotif.foodItemId, isNull);
    });

    test('enforces LOCATION_IN_USE 409 on active and inactive posts', () async {
      final repo = LocalTitikLaparRepository();

      // Location '1' is used by active post '1' -> 409 on edit & delete.
      await expectLater(
        () => repo.updateLocation(
          '1',
          areaName: 'Beji Edited',
          latitude: -6.361234,
          longitude: 106.821234,
        ),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
      );
      await expectLater(
        () => repo.deleteLocation('1'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
      );

      // Even after completing post '1' (now inactive), location '1' remains referenced!
      await repo.completePost('1');
      await expectLater(
        () => repo.deleteLocation('1'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
      );

      // Unused location '3' can be edited and deleted freely.
      final edited = await repo.updateLocation(
        '3',
        areaName: 'UI Pondok Cina',
        latitude: -6.364910,
        longitude: 106.832110,
      );
      expect(edited.areaName, 'UI Pondok Cina');
      await repo.deleteLocation('3');
    });

    test('handles H-7/H-3/H-1 reminders, DonorContact privacy, and deleteAccount', () async {
      final fixedNow = DateTime(2026, 10, 30, 9, 0);
      final repo = LocalTitikLaparRepository(clock: () => fixedNow);

      // Refresh notifications deduplicates existing H-1, H-3, H-7 items.
      final firstRefresh = await repo.refreshNotifications();
      expect(firstRefresh.created, 0);

      // Add new food expiring in 3 days -> creates H-3 notification.
      await repo.createFood(
        name: 'Tahu putih',
        category: FoodCategory.other,
        purchaseDate: DateTime(2026, 10, 30),
        expirationDate: DateTime(2026, 11, 2),
      );
      final notifs = await repo.listNotifications();
      expect(notifs.any((n) => n.title == 'Pengingat H-3: Tahu putih'), isTrue);

      // DonorContact exposes only username, whatsappNumber, lineId.
      final donor = await repo.getDonorContact(2);
      expect(donor.username, 'rani_p');
      expect(donor.whatsappUrl, 'https://wa.me/6281322004110');

      // Delete account requires confirm=true and matching password.
      await expectLater(
        () => repo.deleteAccount(password: 'wrong', confirm: true),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
      );
      await repo.deleteAccount(password: 'TitikLapar2026!', confirm: true);
      await expectLater(
        () => repo.getProfile(),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
      );
    });

    test('AppState board filtering, 6-per-page pagination, and origin fallback', () async {
      final state = AppState(
        startAuthenticated: true,
        sessionStorage: MemorySessionStorage(),
      );
      addTearDown(state.dispose);

      // Seeded demo has 7 active offers -> page 1 shows 6 with hasMore = true.
      final page1 = state.getBoardOffers(page: 1, sortBy: 'nearest');
      expect(page1.hasOrigin, isTrue);
      expect(page1.visibleCount, 6);
      expect(page1.totalCount, 7);
      expect(page1.hasMore, isTrue);

      final page2 = state.getBoardOffers(page: 2, sortBy: 'nearest');
      expect(page2.visibleCount, 7);
      expect(page2.hasMore, isFalse);

      // Clearing default location disables radius & nearest sorting, falling back to newest.
      await state.updateProfile(
        email: state.profile.email,
        whatsappNumber: state.profile.whatsappNumber,
        lineId: state.profile.lineId,
        defaultLocationId: null,
      );
      final noOriginPage = state.getBoardOffers(radiusKm: 1, sortBy: 'nearest');
      expect(noOriginPage.hasOrigin, isFalse);
      expect(noOriginPage.effectiveRadiusKm, isNull);
      expect(noOriginPage.effectiveSortBy, 'newest');
      expect(noOriginPage.totalCount, 7);
    });
  });
}
