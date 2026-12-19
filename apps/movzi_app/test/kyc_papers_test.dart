import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/data/models/driver_profile.dart';

/// The review names a paper `idFront`, the form and its stored URLs name it
/// `id_front`. When those two names drift apart the driver's rejected paper
/// reads as kept, he re-sends the same unclear photo, and nothing says why.
void main() {
  test('a rejected paper arrives under the name the form looks it up by', () {
    final DriverProfile p = DriverProfile.fromJson(<String, Object?>{
      'id': 'usr_drv_test',
      'kycStatus': 'rejected',
      'kycReason': 'unclear',
      'kycSubmission': <String, Object?>{
        'status': 'rejected',
        'documents': <String, Object?>{
          'idFront': <String, Object?>{'status': 'rejected', 'reason': 'unclear'},
          'idBack': <String, Object?>{'status': 'approved'},
          'licence': <String, Object?>{'status': 'approved'},
          'vehicleRegistration': <String, Object?>{'status': 'approved'},
          'vehiclePhoto': <String, Object?>{'status': 'approved'},
        },
        'paperUrls': <String, Object?>{
          'id_front': '/uploads/a.png',
          'id_back': '/uploads/b.png',
          'licence': '/uploads/c.png',
          'vehicle_registration': '/uploads/d.png',
          'vehicle_photo': '/uploads/e.png',
        },
      },
    });

    for (final String urlKey in p.paperUrls.keys) {
      expect(p.papers.containsKey(urlKey), isTrue,
          reason: 'no state filed under $urlKey, so its row cannot show it');
    }
    expect(p.papers['id_front']!.isRejected, isTrue);
    expect(p.papers['id_front']!.reason, 'unclear');
    expect(p.papers['id_back']!.isApproved, isTrue);
    // The form keeps the accepted papers and leaves only the rejected one to
    // shoot: five empty rows would be five photos he does not owe.
    final List<String> retake = <String>[
      for (final MapEntry<String, String> e in p.paperUrls.entries)
        if (!(p.papers[e.key]?.isApproved ?? true)) e.key,
    ];
    expect(retake, <String>['id_front']);
  });
}
