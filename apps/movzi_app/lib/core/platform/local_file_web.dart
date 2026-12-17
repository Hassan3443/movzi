import 'package:http/http.dart' as http;

/// True while the captured file is still readable.
///
/// A `blob:` URL from image_picker lives exactly as long as the page that made
/// it, and the browser offers no way to ask whether one is still valid without
/// fetching it. Nothing evicts a blob out from under a queued upload, so a
/// non-empty path counts as present; a dead one fails at upload instead.
bool localFileExists(String path) => path.isNotEmpty;

/// Fetches a `blob:` URL through the browser's loader, the only thing that can
/// read one.
Future<List<int>> readLocalFileBytes(String path) async {
  final Uri uri = Uri.parse(path);
  final http.Response response = await http.get(uri);
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw http.ClientException('Could not read the captured photo.', uri);
  }
  return response.bodyBytes;
}
