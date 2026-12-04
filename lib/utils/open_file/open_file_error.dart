/// Why a file could not be opened, worded for the user.
class OpenFileError implements Exception {
  final String message;

  const OpenFileError(this.message);

  @override
  String toString() => message;
}
