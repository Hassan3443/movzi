import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/job.dart';
import '../../data/models/zone.dart';
import '../../data/state/request_flow_controller.dart';
import '../../data/state/zones_controller.dart';
import 'request/request_flow_screen.dart';

/// Book the same move again, from the route and the cargo, not from the quote.
///
/// The spec is explicit about what may be carried over: pickup, dropoff, the
/// items and the extra services. What must not be carried over is the old
/// price, the old delivery code, the old payment confirmation, the old time or
/// the old driver - so the flow starts with a fresh quote, and the customer
/// still edits anything before sending.
void rebookJob(BuildContext context, WidgetRef ref, Job job, {int step = 0}) {
  final List<Zone> zoneList = ref.read(zonesProvider).valueOrNull ?? const <Zone>[];
  ref.read(requestFlowProvider.notifier).startFromJob(job, zoneList, step: step);
  Navigator.of(context).push<void>(MaterialPageRoute<void>(
    builder: (_) => const RequestFlowScreen(fromRebook: true),
  ));
}
