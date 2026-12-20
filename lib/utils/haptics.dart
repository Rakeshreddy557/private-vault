import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

void vaultMediumImpact() {
  if (!kIsWeb) HapticFeedback.mediumImpact();
}

void vaultSelectionClick() {
  if (!kIsWeb) HapticFeedback.selectionClick();
}
