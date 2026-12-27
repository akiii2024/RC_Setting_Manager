import 'package:flutter/widgets.dart' show StringCharacters;

enum CustomFieldNameError { empty, tooLong, duplicate }

CustomFieldNameError? validateCustomFieldName(
  String input,
  Iterable<String> existingNames,
) {
  final name = input.trim();
  if (name.isEmpty) return CustomFieldNameError.empty;
  if (name.characters.length > 30) return CustomFieldNameError.tooLong;
  if (existingNames.any((existing) => existing.trim() == name)) {
    return CustomFieldNameError.duplicate;
  }
  return null;
}

String nextCustomFieldKey(Set<String> reservedKeys) {
  var index = 1;
  while (reservedKeys.contains('customField$index')) {
    index++;
  }
  return 'customField$index';
}
