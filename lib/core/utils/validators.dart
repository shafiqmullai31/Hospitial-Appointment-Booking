class Validators {
  static String? required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  static String? email(String? v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid e-mail';

  static String? phone(String? v) =>
      RegExp(r'^\+?[0-9 \-]{7,15}$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid phone number';

  static String? password(String? v) => (v ?? '').length >= 8 ? null : 'At least 8 characters';

  static String? nonNegativeInt(String? v) {
    final n = int.tryParse(v?.trim() ?? '');
    return n == null || n < 0 ? 'Enter a whole number' : null;
  }
}
