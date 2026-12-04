import 'package:flutter_hbb/common/widgets/desk_rule_connection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizes direct IPv4 and IPv6 endpoints', () {
    expect(normalizeDeskRuleAddress('192.168.1.5'), '192.168.1.5:21118');
    expect(normalizeDeskRuleAddress('192.168.1.5:22000'), '192.168.1.5:22000');
    expect(normalizeDeskRuleAddress('fd00::1'), '[fd00::1]:21118');
    expect(normalizeDeskRuleAddress('[fd00::1]:21118'), '[fd00::1]:21118');
  });

  test('rejects invalid or unreachable direct endpoints', () {
    for (final address in [
      '',
      'workstation',
      '0.0.0.0',
      '127.0.0.1',
      '::1',
      '0.0.0.0:21118',
      '224.0.0.1:21118',
      '224.0.0.1',
      '192.168.1.5:0',
      '192.168.1.5:65536',
    ]) {
      expect(normalizeDeskRuleAddress(address), isNull, reason: address);
    }
  });
}
