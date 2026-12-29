import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';

void main() {
  test('store route detected as marketplace', () {
    expect(
      MarketConfig.detectInitialSectionFromUri(
        Uri.parse('https://tmg.global/store/biz_123'),
      ),
      'marketplace',
    );
  });
  test('store business id extracted and decoded', () {
    expect(
      MarketConfig.storeBusinessIdFromUri(
        Uri.parse('https://tmg.global/store/biz%20123'),
      ),
      'biz 123',
    );
    expect(
      MarketConfig.storeBusinessIdFromUri(
        Uri.parse('https://tmg.global/marketplace'),
      ),
      isNull,
    );
  });
}
