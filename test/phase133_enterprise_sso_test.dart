import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/enterprise_sso_service.dart';

void main() {
  test('EnterpriseSsoService maps provider labels & handles offline Firebase gracefully', () async {
    expect(
      EnterpriseSsoService.providerDisplayName(
        EnterpriseSsoProvider.googleWorkspace,
      ),
      'Google Workspace',
    );
    expect(
      EnterpriseSsoService.providerDisplayName(
        EnterpriseSsoProvider.microsoftEntraId,
      ),
      'Microsoft Entra ID',
    );

    final store = TmgStore();
    final res = await EnterpriseSsoService.signInWithSso(
      store: store,
      provider: EnterpriseSsoProvider.microsoftEntraId,
    );
    expect(res.success, isFalse);
    expect(res.message, contains('Microsoft Entra ID'));
  });
}
