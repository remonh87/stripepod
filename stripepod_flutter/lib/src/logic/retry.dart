/// Runs [action] again while it throws or [retryWhen] says so. The last
/// attempt counts: its result is returned, or its error thrown, as it is.
Future<T> simpleRetry<T>({
  required Future<T> Function() action,
  required bool Function(T result) retryWhen,
  int maxAttempts = 5,
  Duration delay = const Duration(seconds: 2),
}) async {
  for (var attempt = 1; ; attempt++) {
    try {
      final result = await action();
      if (attempt == maxAttempts || !retryWhen(result)) return result;
    } catch (_) {
      if (attempt == maxAttempts) rethrow;
    }
    await Future<void>.delayed(delay);
  }
}
