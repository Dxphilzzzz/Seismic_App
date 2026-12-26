import 'dart:async';
import 'dart:io';

/// Does this phone reach the internet? Used only while the app is offline, to
/// tell "no internet" from "the server does not answer".
///
/// HTTPS on purpose: the node's own Wi-Fi answers every name with its portal
/// (10.0.0.1), which cannot pass the certificate check. Being on a Wi-Fi is
/// therefore not enough. The address is Google's public connection check.
Future<bool> internetWorks() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final status = await () async {
      final request = await client.getUrl(
        Uri.https('www.gstatic.com', '/generate_204'),
      );
      return (await request.close()).statusCode;
    }().timeout(const Duration(seconds: 5));
    return status == HttpStatus.noContent;
  } catch (_) {
    return false;
  } finally {
    client.close(force: true);
  }
}
