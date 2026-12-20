import 'dart:convert';

String? validateUsername(String value) {
  final username = value.trim();
  if (username.length < 3 || username.length > 20) {
    return 'Use 3 to 20 characters.';
  }
  if (!RegExp(r'^[A-Za-z0-9_]+$').hasMatch(username)) {
    return 'Use only letters, numbers, and underscores.';
  }
  return null;
}

String? validatePassword(String password) {
  if (password.length < 8) return 'Use at least 8 characters.';
  if (!RegExp(r'[A-Za-z]').hasMatch(password)) {
    return 'Include at least one letter.';
  }
  if (!RegExp(r'[0-9]').hasMatch(password)) {
    return 'Include at least one number.';
  }
  if (utf8.encode(password).length > 72) {
    return 'Use no more than 72 UTF-8 bytes.';
  }
  return null;
}

String? validatePasswordMatch(String password, String confirm) {
  if (confirm.isEmpty) return 'Confirm your password.';
  return password == confirm ? null : 'Passwords do not match.';
}

class Validators {
  static String? username(String? value) => validateUsername(value ?? '');
  static String? password(String? value) => validatePassword(value ?? '');
  static String? passwordMatch(String? value, String password) =>
      validatePasswordMatch(password, value ?? '');
}
