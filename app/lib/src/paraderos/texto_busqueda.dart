/// Street words as typed, read as the stops file's abbreviations.
const streetWords = {
  'calle': 'cl',
  'cl': 'cl',
  'carrera': 'kr',
  'cra': 'kr',
  'kr': 'kr',
  'avenida': 'av',
  'av': 'av',
  'diagonal': 'dg',
  'dg': 'dg',
  'transversal': 'tv',
  'tv': 'tv',
};

/// The other abbreviation a street word also matches: CL also AC, KR also AK.
const alsoMatches = {'cl': 'ac', 'kr': 'ak'};

/// Whether [typed] starts [word], a typed street word also matching its
/// abbreviations.
bool startsWord(String typed, String word) {
  if (word.startsWith(typed)) return true;
  final short = streetWords[typed];
  return short != null && (word == short || word == alsoMatches[short]);
}

/// The folded words of [text], letters and digits only.
List<String> textWords(String text) => [
  for (final w in foldText(
    text,
  ).replaceAll('.', '').split(RegExp('[^a-z0-9]+')))
    if (w.isNotEmpty) w,
];

const _accents = {
  'á': 'a',
  'é': 'e',
  'í': 'i',
  'ó': 'o',
  'ú': 'u',
  'ü': 'u',
  'ñ': 'n',
};

/// [text] in lower case without accents, spaces collapsed.
String foldText(String text) {
  final out = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    out.write(_accents[char] ?? char);
  }
  return out.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}
