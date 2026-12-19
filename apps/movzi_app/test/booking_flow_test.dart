import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/data/api/api_exception.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/quote.dart';
import 'package:movzi_app/data/models/requests.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/repositories/quote_repository.dart';
import 'package:movzi_app/data/state/request_flow_controller.dart';

/// Audit pages 6 and 7: the price reply landed on the draft after the network wait, so a
/// late reply could overwrite an address the customer had just changed; and a booking
/// whose reply was lost went out again with a fresh key, which is how one quote could be
/// booked twice.
Zone _zone(String id) => Zone.fromJson(<String, Object?>{
      'id': id,
      'name': id,
      'nameAr': id,
      'city': 'Cairo',
      'lat': 30.0,
      'lng': 31.0,
    });

class _Quotes extends Fake implements QuoteRepository {
  _Quotes({this.onQuote});

  /// Runs inside the first `createQuote` call, before it returns: the customer editing
  /// the address while the price is in flight.
  final FutureOr<void> Function()? onQuote;
  int calls = 0;

  @override
  Future<Quote> createQuote(QuoteRequestBody body) async {
    calls += 1;
    if (calls == 1 && onQuote != null) await onQuote!();
    return Quote.fromJson(<String, Object?>{
      'quoteId': 'q$calls',
      'vehicle': <String, Object?>{'code': 'V1'},
      'total': 500 + calls,
      'lineItems': const <Object?>[],
    });
  }

  @override
  Future<UploadedPhoto> uploadPhoto({required String quoteId, required String filePath}) async =>
      UploadedPhoto.fromJson(<String, Object?>{'photoId': 'ph-$filePath'});
}

class _Jobs extends Fake implements JobRepository {
  final List<String> keys = <String>[];
  int fail = 1;

  @override
  Future<Job> createJob(CreateJobBody body, {String? idempotencyKey}) async {
    keys.add(idempotencyKey ?? '');
    if (fail > 0) {
      fail -= 1;
      throw const ApiException(failure: ApiFailure.timeout, message: 'reply lost');
    }
    return Job.fromJson(<String, Object?>{
      'id': 'job_new',
      'status': 'requested',
      'createdAt': '2026-12-19T10:00:00Z',
      'pricing': <String, Object?>{'total': 500},
    });
  }
}

RequestFlowController _controller(_Quotes quotes, _Jobs jobs) {
  final RequestFlowController controller = RequestFlowController(quotes: quotes, jobs: jobs);
  controller.setPickup(_zone('zn_nasr_city'), '12 Abbas El Akkad');
  controller.setDropoff(_zone('zn_heliopolis'), '5 Baghdad St');
  controller.addItem(const QuoteItemDraft(category: 'fridge', quantity: 1));
  return controller;
}

void main() {
  test('a price reply for an address the customer already changed is dropped', () async {
    late RequestFlowController controller;
    final _Quotes quotes = _Quotes(onQuote: () {
      // The customer edits the address while the price request is in flight.
      controller.setPickupAddress('17 Makram Ebeid');
    });
    final _Jobs jobs = _Jobs();
    controller = _controller(quotes, jobs);

    final bool priced = await controller.requestQuote();
    expect(priced, isFalse);
    // Nothing from the stale reply was applied: no quote, and the flow did not jump to
    // the price step with a number that belongs to the old address.
    expect(controller.state.quote, isNull);
    expect(controller.state.step, isNot(3));
    expect(controller.state.pickupAddress, '17 Makram Ebeid');
  });

  test('a lost booking reply retries the same key instead of booking twice', () async {
    final _Jobs _jobs = _Jobs();
    final RequestFlowController controller = _controller(_Quotes(), _jobs);
    await controller.requestQuote();
    controller.setReceiver(name: 'Hoda Kamel', phone: '+201000000051');
    final _Jobs jobs = _jobs;

    final Job? first = await controller.book();
    expect(first, isNull); // the reply was lost
    final Job? second = await controller.book();
    expect(second, isNotNull);
    expect(jobs.keys, hasLength(2));
    expect(jobs.keys.first, isNotEmpty);
    expect(jobs.keys.first, jobs.keys.last);
    // A completed booking clears the key, so the next booking is its own attempt.
    expect(controller.state.bookingKey, isNull);
  });

  test('counts the photos the server took, not the ones the customer chose', () {
    const RequestDraft draft = RequestDraft(
      photoPaths: <String>['a', 'b', 'c'],
      photosUploaded: 2,
      photosRequested: 3,
    );
    expect(draft.photosFailed, 1);
  });
}
