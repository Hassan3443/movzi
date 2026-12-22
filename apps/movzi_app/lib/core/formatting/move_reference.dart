/// The reference a person reads and says out loud.
///
/// Ids arrive in three shapes: `job_<opaque>`, `job_seed_<n>`, and the server's
/// public reference `MVZ-2481`. Slicing the last six characters of the raw id
/// gave "#eed_13" for a seeded move and "Z-2481" for a public one - a chopped
/// number nobody can quote to support. One function, so every screen that
/// prints a move reference prints the same string.
String moveReferenceOf(String id) {
  String rest = id;
  for (final String prefix in <String>['job_seed_', 'job_']) {
    if (rest.startsWith(prefix)) {
      rest = rest.substring(prefix.length);
      break;
    }
  }
  // Seeded ids carry a padded counter (`seed_01`); the padding is an artefact
  // of the seed, not something a reader needs, so #1, #4, #13.
  if (RegExp(r'^[0-9]+$').hasMatch(rest)) {
    rest = rest.replaceFirst(RegExp(r'^0+(?=[0-9])'), '');
  }
  // A reference that already reads as one - two to four letters, a hyphen,
  // digits - is kept whole.
  if (RegExp(r'^[A-Za-z]{2,4}-[0-9]+$').hasMatch(rest)) return rest;
  return rest.length <= 6 ? rest : rest.substring(rest.length - 6);
}
