import 'dart:convert';
import 'dart:io';

/// HTTP auth schemes are case insensitive.
final RegExp _bearerPattern = RegExp(r'^Bearer +(\S+)$', caseSensitive: false);

/// Constant-time for equal lengths; only the length leaks.
bool constantTimeEquals(String a, String b) {
  final aBytes = utf8.encode(a);
  final bBytes = utf8.encode(b);
  var difference = aBytes.length ^ bBytes.length;
  final length = aBytes.length > bBytes.length ? aBytes.length : bBytes.length;
  for (var i = 0; i < length; i++) {
    final aByte = i < aBytes.length ? aBytes[i] : 0;
    final bByte = i < bBytes.length ? bBytes[i] : 0;
    difference |= aByte ^ bByte;
  }
  return difference == 0;
}

/// Requires exactly one matching header. An empty [expected] rejects all.
bool hasValidBearerToken(HttpRequest request, String expected) {
  if (expected.isEmpty) return false;
  final values = request.headers[HttpHeaders.authorizationHeader];
  if (values == null || values.length != 1) return false;
  final match = _bearerPattern.firstMatch(values.single.trim());
  if (match == null) return false;
  final presented = match.group(1)!;
  return constantTimeEquals(presented, expected);
}
