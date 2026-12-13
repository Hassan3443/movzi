import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import '../models/paginated.dart';
import '../models/quote.dart';
import '../models/requests.dart';
import '../models/zone.dart';

class QuoteRepository {
  QuoteRepository(this._api);

  final ApiClient _api;

  Future<List<Zone>> zones() async {
    final Object? body = await _api.getRaw('/zones');
    return Paginated<Zone>.fromAny<Zone>(body, Zone.fromJson).items;
  }

  Future<Quote> createQuote(QuoteRequestBody request) async {
    final Map<String, Object?> body = await _api.post(
      '/quotes',
      body: request.toJson(),
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return Quote.fromJson(body);
  }

  /// Uploads one photo and returns its server id, which the quote body then
  /// carries in `photoIds`.
  Future<UploadedPhoto> uploadPhoto({
    required String quoteId,
    required String filePath,
  }) async {
    final http.MultipartFile photo =
        await _api.file('photo', filePath, filename: 'load.jpg');
    final Map<String, Object?> body = await _api.postMultipart(
      '/quotes/$quoteId/photos',
      files: <http.MultipartFile>[photo],
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return UploadedPhoto.fromJson(body);
  }
}
