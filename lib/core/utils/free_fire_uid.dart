/// A Free Fire player UID is 8 to 12 digits. The server applies the same rule
/// when registering (functions/index.js, FF_UID_RE), so keep the two in step.
final _digitsOnly = RegExp(r'^\d+$');
final _validUid = RegExp(r'^\d{8,12}$');

bool isValidFreeFireUid(String? value) => _validUid.hasMatch((value ?? '').trim());

/// Form-field validator for the Free Fire UID.
String? validateFreeFireUid(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Free Fire UID is required';
  if (!_digitsOnly.hasMatch(v)) return 'UID must contain digits only';
  if (!_validUid.hasMatch(v)) return 'UID must be 8 to 12 digits';
  return null;
}
