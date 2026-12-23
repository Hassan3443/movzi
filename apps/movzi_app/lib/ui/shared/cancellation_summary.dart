import '../../core/formatting/money_format.dart';

String cancellationSummary(Map<String, Object?> preview, bool arabic) {
  final String amount = MoneyFormat.egp((preview['charge'] as num).toInt(), arabic: arabic);
  return <String>[
    arabic ? 'إجمالي رسوم الإلغاء $amount' : 'Cancellation total $amount',
    if (preview['includesFreeReturn'] == true)
      arabic ? 'رحلة الرجوع هتتلغي من غير رسوم إضافية.' : 'The return leg will also be cancelled at no extra cost.',
    if (preview['returnRequired'] == true)
      arabic ? 'السواق هيرجّع البضاعة لمكان التحميل.' : 'The driver must return the goods to pickup.',
  ].join('\n');
}

String previewError(Object error, bool ar) {
  final String message = error.toString();
  if (message.contains('return_leg_in_flight')) {
    return ar ? 'راجع رسوم رحلة الرجوع والغيها الأول.' : 'Review and cancel the return leg first.';
  }
  if (message.contains('Cash already received')) {
    return ar ? 'اتسجل تحصيل كاش. تواصل مع الدعم قبل الإلغاء.' : 'Cash was received. Contact support before cancelling.';
  }
  return ar ? 'تعذّر حساب رسوم الإلغاء. حدّث النقلة وحاول تاني.' : 'Unable to quote cancellation. Refresh the move and retry.';
}
