String normalizeWebsiteValue(String value) {
  return value.toLowerCase().replaceAll(RegExp(r'\s+'), '');
}

String canonicalizeWebsiteValue(String value) {
  final text = normalizeWebsiteValue(value);
  if (text.isEmpty) return text;
  return text.startsWith('http://') || text.startsWith('https://')
      ? text
      : 'https://$text';
}

bool isValidWebsiteValue(String value) {
  final text = normalizeWebsiteValue(value);
  if (text.isEmpty) return true;

  final candidate = canonicalizeWebsiteValue(text);
  final uri = Uri.tryParse(candidate);
  final host = uri?.host.toLowerCase() ?? '';

  final isValidHost =
      host.contains('.') &&
      RegExp(r'^[a-z0-9.-]+$').hasMatch(host) &&
      host
          .split('.')
          .every(
            (label) =>
                label.isNotEmpty &&
                !label.startsWith('-') &&
                !label.endsWith('-'),
          ) &&
      RegExp(r'^[a-z]{2,}$').hasMatch(host.split('.').last);

  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      isValidHost;
}
