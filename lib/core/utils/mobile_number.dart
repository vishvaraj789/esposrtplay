/// Indian mobile numbers: 10 digits, starting with 6, 7, 8 or 9.
String? validateMobileNumber(String? value) {
  final digits = (value ?? '').trim();
  if (digits.isEmpty) return 'Mobile number is required';
  if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) return 'Enter a valid 10-digit mobile number';
  return null;
}

/// The 10 digits of a stored "+91XXXXXXXXXX" number, for showing in a form.
String localMobileNumber(String? stored) =>
    (stored ?? '').startsWith('+91') ? stored!.substring(3) : (stored ?? '');