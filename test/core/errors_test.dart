import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/errors.dart';

void main() {
  group('GatewayError classification', () {
    test('401 maps to Unauthorized', () {
      final err = classifyHttpError(401, 'Unauthorized');
      expect(err, isA<UnauthorizedError>());
    });

    test('403 maps to Unauthorized', () {
      final err = classifyHttpError(403, 'Forbidden');
      expect(err, isA<UnauthorizedError>());
    });

    test('404 maps to NotFound', () {
      final err = classifyHttpError(404, 'Not Found');
      expect(err, isA<NotFoundError>());
    });

    test('5xx maps to GatewayError', () {
      final err = classifyHttpError(502, 'Bad Gateway');
      expect(err, isA<GatewayError>());
    });

    test('other 4xx maps to GenericError', () {
      final err = classifyHttpError(400, 'Bad Request');
      expect(err, isA<GenericError>());
    });

    test('network failure maps to NetworkError', () {
      final err = classifySocketError('Connection refused');
      expect(err, isA<NetworkError>());
    });
  });

  group('Odoo auth errors (negative tests, spec §8)', () {
    test('invalid credentials is distinct from a network failure', () {
      final accessDenied = classifyOdooAuthError(
        isAccessDenied: true,
        dbMissing: false,
        message: 'Access Denied',
      );
      expect(accessDenied, isA<CredentialsError>());

      final network = classifyOdooAuthError(
        isAccessDenied: false,
        dbMissing: false,
        message: 'timeout',
      );
      expect(network, isA<NetworkError>());
    });

    test('missing database asks for the db name', () {
      final err = classifyOdooAuthError(
        isAccessDenied: false,
        dbMissing: true,
        message: 'Database undefined',
      );
      expect(err, isA<DatabaseMissingError>());
    });
  });
}