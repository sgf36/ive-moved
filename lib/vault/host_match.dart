/// Shared URL/host matching for vault connectors.
String normalizeVaultHost(String host) {
  var value = host.trim().toLowerCase();
  if (value.contains('://')) {
    value = Uri.tryParse(value)?.host ?? value;
  }
  if (value.startsWith('www.')) value = value.substring(4);
  return value;
}

bool vaultHostMatches(String urlOrHost, String targetHost) {
  final host = normalizeVaultHost(urlOrHost);
  final target = normalizeVaultHost(targetHost);
  if (host.isEmpty || target.isEmpty) return false;
  return host == target ||
      host.endsWith('.$target') ||
      target.endsWith('.$host');
}
