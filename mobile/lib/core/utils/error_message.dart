/// Converts a caught error into a user-facing one-line message.
///
/// API clients throw `Exception(serverMessage)`, whose `toString()` is
/// `"Exception: <serverMessage>"`; only that exact prefix is stripped.
/// (The naive `replaceFirst('Exception: ', '')` also matched *inside*
/// `FormatException: …`, mangling it into `FormatUnexpected …`.)
/// Decoder failures and empty messages collapse to a friendly sentence
/// instead of leaking raw exception text (e.g. a caret line) into the UI.
String errorMessageOf(Object error) {
  if (error is FormatException) {
    return 'Something went wrong while reading the server response. Please try again.';
  }
  final text = error.toString();
  final stripped = text.startsWith('Exception: ')
      ? text.substring('Exception: '.length)
      : text;
  final firstLine = stripped.split('\n').first.trim();
  return firstLine.isEmpty || firstLine == 'Exception'
      ? 'Something went wrong. Please try again.'
      : firstLine;
}
