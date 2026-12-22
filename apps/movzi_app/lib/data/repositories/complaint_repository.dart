import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import '../models/complaint.dart';
import '../models/json_utils.dart';

/// The customer's own complaints. Both routes are scoped on the server to the
/// shipper who booked the move, so nothing here has to filter by owner: the
/// client asking for someone else's case gets a 404, not a list.
class ComplaintRepository {
  ComplaintRepository(this._api);

  final ApiClient _api;

  Future<ComplaintPage> list({String state = 'all', int page = 1, int pageSize = 20}) async {
    final Map<String, Object?> json = await _api.get('/complaints', query: <String, String>{
      if (state.isNotEmpty && state != 'all') 'state': state,
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    });
    return ComplaintPage(
      items: readMapList(json['complaints']).map(Complaint.fromJson).toList(growable: false),
      counts: ComplaintCounts.fromJson(readMap(json['counts'])),
      total: readInt(json['total']),
      page: readInt(json['page'], fallback: page),
      hasMore: json['hasMore'] == true,
    );
  }

  Future<ComplaintDetail> detail(String jobId) async {
    final Map<String, Object?> json = await _api.get('/complaints/$jobId');
    return ComplaintDetail.fromJson(json);
  }

  /// The customer's answer to what ops asked. Text and up to four photos, sent to
  /// the complaint he already has: a second complaint is never created for this.
  Future<ComplaintDetail> answerInfo(String jobId, String body, List<String> photos) async {
    final List<http.MultipartFile> files = <http.MultipartFile>[
      for (int i = 0; i < photos.length; i++)
        await _api.file('photos', photos[i], filename: 'answer-$i.jpg'),
    ];
    await _api.postMultipart(
      '/complaints/$jobId/info',
      fields: <String, String>{'body': body},
      files: files,
    );
    return detail(jobId);
  }
}

/// One page of complaints plus the counts the chips show.
class ComplaintPage {
  const ComplaintPage({
    required this.items,
    required this.counts,
    this.total = 0,
    this.page = 1,
    this.hasMore = false,
  });

  final List<Complaint> items;
  final ComplaintCounts counts;
  final int total;
  final int page;
  final bool hasMore;

  bool get isEmpty => items.isEmpty;

  ComplaintPage copyWith({List<Complaint>? items, bool? hasMore, int? page}) => ComplaintPage(
        items: items ?? this.items,
        counts: counts,
        total: total,
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
      );
}
