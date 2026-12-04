import 'dart:io';

const int deskRuleDefaultPort = 21118;

String? normalizeDeskRuleAddress(String value) {
  final input = value.trim();
  if (input.isEmpty) return null;

  final direct = InternetAddress.tryParse(input);
  if (direct != null) {
    if (direct.isLoopback ||
        direct.isMulticast ||
        direct.address == '0.0.0.0' ||
        direct.address == '::') {
      return null;
    }
    final host = direct.type == InternetAddressType.IPv6
        ? '[${direct.address}]'
        : direct.address;
    return '$host:$deskRuleDefaultPort';
  }

  final match =
      RegExp(r'^\[([^\]]+)\](?::(\d+))?$|^([^:]+):(\d+)$').firstMatch(input);
  if (match == null) return null;

  final host = match.group(1) ?? match.group(3)!;
  final port = int.tryParse(match.group(2) ?? match.group(4)!);
  final address = InternetAddress.tryParse(host);
  if (address == null ||
      address.isLoopback ||
      address.isMulticast ||
      address.address == '0.0.0.0' ||
      address.address == '::' ||
      port == null ||
      port <= 0 ||
      port > 65535) {
    return null;
  }

  final hostText = address.type == InternetAddressType.IPv6
      ? '[${address.address}]'
      : address.address;
  return '$hostText:$port';
}
