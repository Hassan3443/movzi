import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/job.dart';
import '../models/quote.dart';
import '../models/requests.dart';
import '../models/zone.dart';
import '../repositories/job_repository.dart';
import '../repositories/quote_repository.dart';
import 'providers.dart';

/// One "kind of item" row in the request flow. Sizes are optional because a
/// customer photographing a fridge should not be asked for its dimensions.
class QuoteItemDraft {
  const QuoteItemDraft({
    required this.category,
    this.quantity = 1,
    this.lengthCm,
    this.widthCm,
    this.heightCm,
    this.weightKg,
  });

  /// `furniture`, `appliance`, `cartons`, `stock`, `other`.
  final String category;
  final int quantity;
  final double? lengthCm;
  final double? widthCm;
  final double? heightCm;
  final double? weightKg;

  QuoteItemBody toBody() {
    return QuoteItemBody(
      category: category,
      quantity: quantity,
      lengthCm: lengthCm,
      widthCm: widthCm,
      heightCm: heightCm,
      weightKg: weightKg,
    );
  }

  QuoteItemDraft copyWith({
    String? category,
    int? quantity,
    double? lengthCm,
    double? widthCm,
    double? heightCm,
    double? weightKg,
  }) {
    return QuoteItemDraft(
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      lengthCm: lengthCm ?? this.lengthCm,
      widthCm: widthCm ?? this.widthCm,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
    );
  }
}

/// Everything the customer has entered so far, plus the quote and the chosen
/// class. Held above the step pages so Back never loses an answer.
class RequestDraft {
  const RequestDraft({
    this.step = 0,
    this.items = const <QuoteItemDraft>[],
    this.photoPaths = const <String>[],
    this.photoIds = const <String>[],
    this.pickupZone,
    this.dropoffZone,
    this.pickupAddress = '',
    this.dropoffAddress = '',
    this.scheduledNow = true,
    this.scheduledAt,
    this.needsLoadingHelp = false,
    this.pickupFloor = 0, this.dropoffFloor = 0,
    this.pickupLift = false, this.dropoffLift = false,
    this.stairsFloors = 0,
    this.quote,
    this.selectedVehicleCode,
    this.receiverName = '',
    this.receiverPhone = '',
    this.notes = '',
    this.paymentMethod = 'cod',
    this.quoteBusy = false,
    this.bookingBusy = false,
    this.quoteError,
    this.bookingError,
    this.job,
    this.rebookedFromRef,
    this.photosUploaded = 0,
    this.photosRequested = 0,
    this.bookingKey,
  });

  final int step;
  final List<QuoteItemDraft> items;

  /// Local file paths, kept so a failed upload can be retried and so the
  /// review step can show the customer their own photo.
  final List<String> photoPaths;
  final List<String> photoIds;

  /// How many of the chosen photos the server actually took, and how many were chosen.
  /// The step counter used to be built from the chosen files, so a photo that failed to
  /// upload looked like one that arrived (audit page 6).
  final int photosUploaded;
  final int photosRequested;

  /// The idempotency key of the booking in flight. One key per logical attempt: a lost
  /// reply or a second tap retries the same key instead of booking twice.
  final String? bookingKey;

  /// Photos the customer chose that the server did not take.
  int get photosFailed => photosRequested - photosUploaded;

  final Zone? pickupZone;
  final Zone? dropoffZone;
  final String pickupAddress;
  final String dropoffAddress;

  final bool scheduledNow;
  final DateTime? scheduledAt;

  final bool needsLoadingHelp;
  final int pickupFloor, dropoffFloor;
  final bool pickupLift, dropoffLift;
  final int stairsFloors;

  final Quote? quote;

  /// The class the customer settled on. Starts as the estimator's pick.
  final String? selectedVehicleCode;

  final String receiverName;
  final String receiverPhone;
  final String notes;
  final String paymentMethod;

  final bool quoteBusy;
  final bool bookingBusy;
  final Object? quoteError;
  final Object? bookingError;

  /// Set once the booking succeeds, so the confirm page can move to tracking.
  final Job? job;

  /// The move this booking was started from, when the customer pressed «احجز
  /// تاني» on a cancelled one. It is shown in the flow so a re-book is visibly
  /// the child of the move that failed, not a fresh request that lost its past.
  final String? rebookedFromRef;

  /// Four steps, not five: the last look moved into a sheet on the price screen, so the
  /// customer is not sent to a second page to confirm what they just saw.
  static const int stepCount = 4;

  String get effectiveVehicleCode {
    // An empty selection is no selection: the quote's own class is what the
    // customer is looking at until they pick another one.
    final String selected = (selectedVehicleCode ?? '').trim();
    if (selected.isNotEmpty) {
      return selected;
    }
    return quote?.vehicle.code ?? '';
  }

  int get total {
    final Quote? current = quote;
    if (current == null) {
      return 0;
    }
    return current.totalFor(effectiveVehicleCode);
  }

  bool get hasItems => items.isNotEmpty;
  bool get hasZones => pickupZone != null && dropoffZone != null;
  bool get hasAddresses => pickupAddress.trim().isNotEmpty && dropoffAddress.trim().isNotEmpty;
  bool get hasSchedule => scheduledNow || scheduledAt != null;
  bool get hasReceiver => receiverName.trim().length >= 2 && receiverPhone.trim().length >= 10;

  /// The first step that is not answered, or [stepCount] when all are.
  int get firstIncompleteStep {
    if (!hasItems) {
      return 0;
    }
    if (!hasZones || !hasAddresses || stairsFloors > 40) {
      return 1;
    }
    if (!hasSchedule) {
      return 2;
    }
    if (quote == null) {
      return 3;
    }
    return 4;
  }

  RequestDraft copyWith({
    int? step,
    List<QuoteItemDraft>? items,
    List<String>? photoPaths,
    List<String>? photoIds,
    Zone? pickupZone,
    Zone? dropoffZone,
    String? pickupAddress,
    String? dropoffAddress,
    bool? scheduledNow,
    DateTime? scheduledAt,
    bool? needsLoadingHelp,
    int? pickupFloor, int? dropoffFloor,
    bool? pickupLift, bool? dropoffLift,
    int? stairsFloors,
    Quote? quote,
    String? selectedVehicleCode,
    String? receiverName,
    String? receiverPhone,
    String? notes,
    String? paymentMethod,
    bool? quoteBusy,
    bool? bookingBusy,
    String? rebookedFromRef,
    Object? quoteError,
    Object? bookingError,
    bool clearQuoteError = false,
    bool clearBookingError = false,
    bool clearQuote = false,
    bool clearVehicle = false,
    bool clearBookingKey = false,
    int? photosUploaded,
    int? photosRequested,
    String? bookingKey,
    Job? job,
  }) {
    return RequestDraft(
      step: step ?? this.step,
      items: items ?? this.items,
      photoPaths: photoPaths ?? this.photoPaths,
      photoIds: photoIds ?? this.photoIds,
      pickupZone: pickupZone ?? this.pickupZone,
      dropoffZone: dropoffZone ?? this.dropoffZone,
      pickupAddress: pickupAddress ?? this.pickupAddress,
      dropoffAddress: dropoffAddress ?? this.dropoffAddress,
      scheduledNow: scheduledNow ?? this.scheduledNow,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      needsLoadingHelp: needsLoadingHelp ?? this.needsLoadingHelp,
      pickupFloor: pickupFloor ?? this.pickupFloor, dropoffFloor: dropoffFloor ?? this.dropoffFloor,
      pickupLift: pickupLift ?? this.pickupLift, dropoffLift: dropoffLift ?? this.dropoffLift,
      stairsFloors: stairsFloors ?? this.stairsFloors,
      quote: clearQuote ? null : (quote ?? this.quote),
      // A new price is a new booking attempt; the old key must not be replayed onto it.
      bookingKey: clearQuote || quote != null ? null : (clearBookingKey ? null : (bookingKey ?? this.bookingKey)),
      selectedVehicleCode: clearVehicle ? null : (selectedVehicleCode ?? this.selectedVehicleCode),
      receiverName: receiverName ?? this.receiverName,
      receiverPhone: receiverPhone ?? this.receiverPhone,
      notes: notes ?? this.notes,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      quoteBusy: quoteBusy ?? this.quoteBusy,
      bookingBusy: bookingBusy ?? this.bookingBusy,
      rebookedFromRef: rebookedFromRef ?? this.rebookedFromRef,
      photosUploaded: photosUploaded ?? this.photosUploaded,
      photosRequested: photosRequested ?? this.photosRequested,
      quoteError: clearQuoteError ? null : (quoteError ?? this.quoteError),
      bookingError: clearBookingError ? null : (bookingError ?? this.bookingError),
      job: job ?? this.job,
    );
  }
}

/// Drives the five-step request flow. All the network calls for it live here,
/// so the step widgets stay presentational.
class RequestFlowController extends StateNotifier<RequestDraft> {
  RequestFlowController({
    required QuoteRepository quotes,
    required JobRepository jobs,
  })  : _quotes = quotes,
        _jobs = jobs,
        super(const RequestDraft());

  final QuoteRepository _quotes;
  final JobRepository _jobs;

  void reset() => state = const RequestDraft();

  /// A re-booking: the same route, the same goods, the same receiver, and a
  /// fresh price. Nothing is carried that could be stale — the quote, the class
  /// and the schedule are the customer's to confirm again, because a cancelled
  /// move's price is a fact about a moment that has passed.
  void startFromJob(Job job, List<Zone> zones, {int step = 0}) {
    Zone? zoneById(String? id) {
      if (id == null) return null;
      for (final Zone zone in zones) {
        if (zone.id == id) return zone;
      }
      return null;
    }

    state = RequestDraft(
      step: step,
      items: <QuoteItemDraft>[
        for (final JobItem item in job.items)
          QuoteItemDraft(
            category: item.category,
            quantity: item.quantity,
            lengthCm: item.lengthCm,
            widthCm: item.widthCm,
            heightCm: item.heightCm,
            weightKg: item.weightKg,
          ),
      ],
      pickupZone: zoneById(job.pickupZoneId),
      dropoffZone: zoneById(job.dropoffZoneId),
      pickupAddress: job.pickupAddress ?? '',
      dropoffAddress: job.dropoffAddress ?? '',
      receiverName: job.receiverName ?? '',
      receiverPhone: job.receiverPhone ?? '',
      notes: job.notes ?? '',
      rebookedFromRef: job.shortRef,
    );
  }

  /// Dev-only: opens the flow on [step] with a draft already filled, so the
  /// screenshot harness can photograph steps 2-4. The steps are form-gated, so
  /// a browser cannot type its way there; this is the seam that lets the flow
  /// be photographed rather than fought. Compiled into dev builds only.
  Future<void> seedForScreenshots(int step, List<Zone> zones) async {
    if (zones.length < 2) {
      return;
    }
    // Cairo zones, so the addresses in the shot match the zones above them.
    final List<Zone> cairo = zones
        .where((Zone z) => z.city.contains('القاهرة') || z.city.toLowerCase().contains('cairo'))
        .toList(growable: false);
    final List<Zone> pool = cairo.length >= 2 ? cairo : zones;
    final Zone pickup = pool.firstWhere((Zone z) => z.displayName(true).contains('نصر'),
        orElse: () => pool.first);
    final Zone dropoff = pool.firstWhere((Zone z) => z.displayName(true).contains('المعادي'),
        orElse: () => pool.last);
    state = state.copyWith(
      items: const <QuoteItemDraft>[
        QuoteItemDraft(category: 'furniture', quantity: 2, weightKg: 40),
      ],
      pickupZone: pickup,
      pickupAddress: '21 شارع عباس العقاد، مدينة نصر',
      dropoffZone: dropoff,
      dropoffAddress: '43 شارع 9، المعادي',
      receiverName: 'Mona Hassan',
      receiverPhone: '+201000000010',
      notes: 'الدور الثالث، مفيش أسانسير',
    );
    await requestQuote();
    goToStep(step);
  }

  void goToStep(int step) {
    final int clamped =
        step < 0 ? 0 : (step > RequestDraft.stepCount - 1 ? RequestDraft.stepCount - 1 : step);
    state = state.copyWith(step: clamped);
  }

  void next() => goToStep(state.step + 1);
  void back() => goToStep(state.step - 1);

  // --- step 1: what -------------------------------------------------------

  void addItem(QuoteItemDraft item) {
    state = state.copyWith(
      items: <QuoteItemDraft>[...state.items, item],
      clearQuote: true,
      clearVehicle: true,
    );
  }

  void updateItem(int index, QuoteItemDraft item) {
    if (index < 0 || index >= state.items.length) {
      return;
    }
    final List<QuoteItemDraft> next = <QuoteItemDraft>[...state.items];
    next[index] = item;
    state = state.copyWith(items: next, clearQuote: true, clearVehicle: true);
  }

  /// Puts a removed item back where it was. Undo restores the row at its own
  /// index, not at the end: a list that reorders itself on undo is a second
  /// surprise after the one the customer asked to take back.
  void insertItem(int index, QuoteItemDraft item) {
    final int at = index.clamp(0, state.items.length);
    final List<QuoteItemDraft> next = <QuoteItemDraft>[...state.items]..insert(at, item);
    state = state.copyWith(items: next, clearQuote: true, clearVehicle: true);
  }

  void removeItem(int index) {
    if (index < 0 || index >= state.items.length) {
      return;
    }
    final List<QuoteItemDraft> next = <QuoteItemDraft>[...state.items]..removeAt(index);
    state = state.copyWith(items: next, clearQuote: true, clearVehicle: true);
  }

  void addPhoto(String path) {
    if (state.photoPaths.length >= 4 || state.photoPaths.contains(path)) {
      return;
    }
    state = state.copyWith(photoPaths: <String>[...state.photoPaths, path]);
  }

  void removePhoto(String path) {
    state = state.copyWith(
      photoPaths: state.photoPaths.where((String p) => p != path).toList(growable: false),
      photoIds: const <String>[],
      clearQuote: true,
      clearVehicle: true,
    );
  }

  // --- step 2: where ------------------------------------------------------

  void setPickup(Zone zone, String address) {
    state = state.copyWith(
      pickupZone: zone,
      pickupAddress: address,
      clearQuote: true,
      clearVehicle: true,
    );
  }

  /// Swap the two ends, everything that belongs to a place moving with it. The
  /// quote is dropped: the same two points in the other order can price
  /// differently, so the old number is not a quote for this move any more.
  void swapEnds() {
    final Zone? pickupZone = state.pickupZone;
    final Zone? dropoffZone = state.dropoffZone;
    final String pickupAddress = state.pickupAddress;
    final String dropoffAddress = state.dropoffAddress;
    state = state.copyWith(
      pickupZone: dropoffZone,
      dropoffZone: pickupZone,
      pickupFloor: state.dropoffFloor, dropoffFloor: state.pickupFloor,
      pickupLift: state.dropoffLift, dropoffLift: state.pickupLift,
      pickupAddress: dropoffAddress,
      dropoffAddress: pickupAddress,
      clearQuote: true,
      clearVehicle: true,
    );
  }

  /// The address text changes on every keystroke, before a zone is chosen.
  /// It is kept separate from the zone so a customer can type first and pick
  /// the area after.
  void setPickupAddress(String address) {
    state = state.copyWith(
      pickupAddress: address,
      clearQuote: true,
      clearVehicle: true,
    );
  }

  void setDropoffAddress(String address) {
    state = state.copyWith(
      dropoffAddress: address,
      clearQuote: true,
      clearVehicle: true,
    );
  }

  void setDropoff(Zone zone, String address) {
    state = state.copyWith(
      dropoffZone: zone,
      dropoffAddress: address,
      clearQuote: true,
      clearVehicle: true,
    );
  }

  // --- step 3: when -------------------------------------------------------

  void setScheduleNow() {
    state = state.copyWith(
      scheduledNow: true,
      clearQuote: true,
      clearVehicle: true,
    );
  }

  void setScheduledAt(DateTime when) {
    state = state.copyWith(
      scheduledNow: false,
      scheduledAt: when,
      clearQuote: true,
      clearVehicle: true,
    );
  }

  // --- step 4: vehicle and price -----------------------------------------

  void setAccess({required int pickup, required int dropoff,
      required bool pickupLift, required bool dropoffLift}) {
    state = state.copyWith(
      pickupFloor: pickup, dropoffFloor: dropoff,
      pickupLift: pickupLift, dropoffLift: dropoffLift,
      stairsFloors: (pickupLift ? 0 : pickup) + (dropoffLift ? 0 : dropoff),
      clearQuote: true, clearVehicle: true,
    );
  }

  void setExtras({bool? needsLoadingHelp, int? stairsFloors}) {
    state = state.copyWith(
      needsLoadingHelp: needsLoadingHelp ?? state.needsLoadingHelp,
      stairsFloors: stairsFloors ?? state.stairsFloors,
      clearQuote: true,
      clearVehicle: true,
    );
  }

  QuoteRequestBody? _buildBody({List<String> photoIds = const <String>[]}) {
    final Zone? pickup = state.pickupZone;
    final Zone? dropoff = state.dropoffZone;
    if (pickup == null || dropoff == null) {
      return null;
    }
    final DateTime when = state.scheduledNow
        ? DateTime.now().toUtc().add(const Duration(minutes: 20))
        : (state.scheduledAt ?? DateTime.now().toUtc().add(const Duration(hours: 2)));
    return QuoteRequestBody(
      pickupZoneId: pickup.id,
      dropoffZoneId: dropoff.id,
      pickupAddress: state.pickupAddress.trim(),
      dropoffAddress: state.dropoffAddress.trim(),
      scheduledAt: when,
      items: state.items.map((QuoteItemDraft item) => item.toBody()).toList(growable: false),
      needsLoadingHelp: state.needsLoadingHelp,
      stairsFloors: state.stairsFloors,
      photoIds: photoIds,
    );
  }

  /// Prices the job.
  ///
  /// Two calls when the customer added photos: the first quote exists only to
  /// obtain a `quoteId` for `POST /quotes/:id/photos`, then the photos are
  /// uploaded and a second quote is priced with their ids attached, so the
  /// estimate the customer sees is the one that accounts for the evidence.
  /// Everything the price depends on, as one string. A reply that comes back after any
  /// of it changed is a price for a move the customer no longer has: it is dropped
  /// instead of overwriting the draft (audit page 7). The network wait is long enough for
  /// an address edit to land in the middle of it.
  String _inputSignature() {
    final Zone? pickup = state.pickupZone;
    final Zone? dropoff = state.dropoffZone;
    return <String>[
      pickup?.id ?? '',
      dropoff?.id ?? '',
      state.pickupAddress.trim(),
      state.dropoffAddress.trim(),
      state.scheduledNow ? 'now' : (state.scheduledAt?.toUtc().toIso8601String() ?? ''),
      state.needsLoadingHelp ? '1' : '0',
      '${state.stairsFloors}',
      for (final QuoteItemDraft item in state.items)
        '${item.category}:${item.quantity}:${item.lengthCm}:${item.widthCm}:${item.heightCm}:${item.weightKg}',
    ].join('|');
  }

  Future<bool> requestQuote() async {
    final QuoteRequestBody? body = _buildBody();
    if (body == null) {
      return false;
    }
    final String signature = _inputSignature();
    state = state.copyWith(quoteBusy: true, clearQuoteError: true, clearBookingError: true);
    try {
      Quote quote = await _quotes.createQuote(body);
      if (state.photoPaths.isNotEmpty) {
        final List<String> uploaded = <String>[];
        for (final String path in state.photoPaths) {
          try {
            final UploadedPhoto photo =
                await _quotes.uploadPhoto(quoteId: quote.quoteId, filePath: path);
            if (photo.photoId.isNotEmpty) {
              uploaded.add(photo.photoId);
            }
          } on ApiException {
            // A photo that fails to upload must not block the price: the
            // quote still stands, the customer still gets a van.
            continue;
          }
        }
        if (_inputSignature() != signature) {
          // The address or the load changed while the photos uploaded: the reply is for
          // the old inputs. Nothing is applied; the screen asks for a fresh price.
          state = state.copyWith(quoteBusy: false);
          return false;
        }
        if (uploaded.isNotEmpty) {
          final QuoteRequestBody? repriced = _buildBody(photoIds: uploaded);
          if (repriced != null) {
            quote = await _quotes.createQuote(repriced);
          }
        }
        // What the customer chose against what the server accepted: the step counter used
        // to be built from the chosen files, so a failed upload looked like a complete
        // one (audit page 6).
        state = state.copyWith(
          photoIds: uploaded,
          photosUploaded: uploaded.length,
          photosRequested: state.photoPaths.length,
        );
      } else {
        state = state.copyWith(photosUploaded: 0, photosRequested: 0);
      }
      if (_inputSignature() != signature) {
        state = state.copyWith(quoteBusy: false);
        return false;
      }
      state = state.copyWith(
        quote: quote,
        selectedVehicleCode: quote.vehicle.code,
        quoteBusy: false,
        step: 3,
      );
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(quoteBusy: false, quoteError: error);
      return false;
    } on Object catch (error) {
      state = state.copyWith(quoteBusy: false, quoteError: error);
      return false;
    }
  }

  void selectVehicle(String code) {
    state = state.copyWith(selectedVehicleCode: code);
  }

  // --- step 5: confirm ----------------------------------------------------

  void setReceiver({String? name, String? phone}) {
    state = state.copyWith(
      receiverName: name ?? state.receiverName,
      receiverPhone: phone ?? state.receiverPhone,
    );
  }

  void setNotes(String notes) => state = state.copyWith(notes: notes);

  void setPaymentMethod(String method) {
    // Card payment is not live in v1; the UI disables it, and this guard
    // keeps a stale tap from sending a method the backend will reject.
    if (method != 'cod') {
      return;
    }
    state = state.copyWith(paymentMethod: method);
  }

  Future<Job?> book() async {
    final Quote? quote = state.quote;
    if (quote == null || !state.hasReceiver) {
      return null;
    }
    // One key for one logical booking. A reply that is lost on the way back, or a second
    // tap after a timeout, retries the same key, so the server can answer with the job it
    // already created instead of booking the quote twice (audit page 7). The key is
    // cleared only when a job comes back, and dropped when the quote changes.
    final String key = state.bookingKey ?? ApiClient.newIdempotencyKey();
    state = state.copyWith(bookingBusy: true, clearBookingError: true, bookingKey: key);
    try {
      final Job job = await _jobs.createJob(
        CreateJobBody(
          quoteId: quote.quoteId,
          paymentMethod: state.paymentMethod,
          receiverName: state.receiverName.trim(),
          receiverPhone: state.receiverPhone.trim(),
          notes: state.notes,
        ),
        idempotencyKey: key,
      );
      state = state.copyWith(bookingBusy: false, job: job, clearBookingKey: true);
      return job;
    } on ApiException catch (error) {
      state = state.copyWith(bookingBusy: false, bookingError: error);
      return null;
    } on Object catch (error) {
      state = state.copyWith(bookingBusy: false, bookingError: error);
      return null;
    }
  }
}

final StateNotifierProvider<RequestFlowController, RequestDraft> requestFlowProvider =
    StateNotifierProvider<RequestFlowController, RequestDraft>((Ref ref) {
  return RequestFlowController(
    quotes: ref.watch(quoteRepositoryProvider),
    jobs: ref.watch(jobRepositoryProvider),
  );
});
