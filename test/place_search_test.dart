import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:queuego/services/place_search_service.dart';

class _FakePhotonClient extends http.BaseClient {
  final String responseBody;
  Uri? requestedUri;

  _FakePhotonClient(this.responseBody);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestedUri = request.url;
    return http.StreamedResponse(Stream.value(utf8.encode(responseBody)), 200);
  }
}

void main() {
  group('Buscador de direcciones', () {
    test('normaliza lo que escribe el usuario', () {
      expect(
        PhotonPlaceSearchService.normalize('Calle 9 número 16-111'),
        'calle 9 16-111',
      );
      expect(
        PhotonPlaceSearchService.normalize('carrera 8 # 10-65'),
        'carrera 8 10-65',
      );
      // No debe dañar palabras que contienen "no"
      expect(
        PhotonPlaceSearchService.normalize('Avenida Norte'),
        'avenida norte',
      );
    });

    test('convierte la respuesta de Photon en sugerencias', () {
      final json = {
        'features': [
          {
            'geometry': {
              'coordinates': [-73.25, 10.46],
            },
            'properties': {
              'street': 'Calle 9',
              'housenumber': '16-111',
              'district': 'Centro',
              'city': 'Valledupar',
            },
          },
          {
            'geometry': {
              'coordinates': [-73.26, 10.45],
            },
            'properties': {
              'name': 'Clínica Valledupar',
              'street': 'Carrera 8',
              'city': 'Valledupar',
            },
          },
          // sin nombre ni calle: se ignora
          {
            'geometry': {
              'coordinates': [-73.0, 10.0],
            },
            'properties': {'country': 'Colombia'},
          },
        ],
      };

      final result = PhotonPlaceSearchService.parse(json);

      expect(result.length, 2);
      expect(result[0].title, 'Calle 9 # 16-111');
      expect(result[0].label, 'Calle 9 # 16-111, Centro, Valledupar');
      expect(result[0].latitude, 10.46);
      expect(result[0].longitude, -73.25);
      expect(result[1].title, 'Clínica Valledupar');
      expect(result[1].subtitle, 'Carrera 8, Valledupar');
    });

    test('respuesta inválida no rompe la app', () {
      expect(PhotonPlaceSearchService.parse(null), isEmpty);
      expect(PhotonPlaceSearchService.parse({'features': 'x'}), isEmpty);
    });

    test(
      'solo devuelve coincidencias cercanas a la ubicación de referencia',
      () async {
        final client = _FakePhotonClient(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'coordinates': [-73.25, 10.46],
                },
                'properties': {'street': 'Calle 9', 'city': 'Valledupar'},
              },
              {
                'geometry': {
                  'coordinates': [-74.08, 4.61],
                },
                'properties': {'street': 'Calle 10', 'city': 'Bogotá'},
              },
            ],
          }),
        );
        final search = PhotonPlaceSearchService(client: client);

        final results = await search.search(
          'calle 9',
          nearLatitude: 10.4631,
          nearLongitude: -73.2532,
        );

        expect(results.map((result) => result.title), ['Calle 9']);
        final bounds = client.requestedUri!.queryParameters['bbox']!
            .split(',')
            .map(double.parse)
            .toList();
        expect(bounds, hasLength(4));
        expect(bounds[0], greaterThan(-74));
        expect(bounds[2], lessThan(-73));
        expect(client.requestedUri!.queryParameters['lat'], '10.4631');
        expect(client.requestedUri!.queryParameters['lon'], '-73.2532');
      },
    );
  });
}
