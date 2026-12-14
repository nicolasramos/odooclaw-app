import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/navigation_allowlist.dart';

/// The odoo route carries model+resId (CA7); the webview must open the
/// record, and the navigation allowlist must keep the user on the
/// client's Odoo host even with a record context.
void main() {
  group('CA7 record context route (NRA-6112 E2E round 3 residual)', () {
    test('record URL stays inside the allowed host', () {
      // The record URL the viewer builds: <odooUrl>#id=model,resId
      const odooUrl = 'https://odoo.client.es';
      final recordUrl = '$odooUrl/#id=sale.order,42';
      expect(isAllowedOdooNavigation(recordUrl, odooUrl), isTrue);
    });

    test('a lookalike host with a record context is still rejected', () {
      expect(
        isAllowedOdooNavigation(
          'https://odoo.client.es.evil.com/#id=sale.order,42',
          'https://odoo.client.es',
        ),
        isFalse,
      );
    });

    test('javascript scheme with a record context is rejected', () {
      expect(
        isAllowedOdooNavigation(
          'javascript:alert(1)#id=sale.order,42',
          'https://odoo.client.es',
        ),
        isFalse,
      );
    });
  });
}
