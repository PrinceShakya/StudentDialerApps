class ApiException implements Exception {
  const ApiException(this.status, {this.code, this.network = false});

  /// HTTP status; 0 for network errors.
  final int status;

  /// The JSON `error` field, when the backend sent one.
  final String? code;
  final bool network;

  @override
  String toString() => 'ApiException($status, $code${network ? ', network' : ''})';
}
