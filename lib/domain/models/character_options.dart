/// Visible character sex/gender options for e621 uploads.
enum CharacterSex {
  male(label: 'Male', tag: 'male', comboSegment: 'male'),
  female(label: 'Female', tag: 'female', comboSegment: 'female'),
  andromorph(
      label: 'Andromorph', tag: 'andromorph', comboSegment: 'andromorph'),
  gynomorph(label: 'Gynomorph', tag: 'gynomorph', comboSegment: 'gynomorph'),
  hermaphrodite(
    label: 'Hermaphrodite',
    tag: 'hermaphrodite',
    comboSegment: 'hermaphrodite',
  ),
  maleHerm(label: 'Male-Herm', tag: 'maleherm', comboSegment: 'maleherm'),
  ambiguous(
    label: 'Ambiguous',
    tag: 'ambiguous_gender',
    comboSegment: 'ambiguous',
  );

  const CharacterSex({
    required this.label,
    required this.tag,
    required this.comboSegment,
  });

  final String label;
  final String tag;
  final String comboSegment;
}

/// A pairing/combination of two selected [CharacterSex] values (e.g. Male/Female).
class SexCombination {
  const SexCombination({
    required this.first,
    required this.second,
  });

  final CharacterSex first;
  final CharacterSex second;

  String get label => '${first.label}/${second.label}';
  String get tag => '${first.comboSegment}/${second.comboSegment}';
}

/// Generates all unordered pairs (i <= j) in enum order for the selected sexes.
List<SexCombination> generateSexCombinations(Set<CharacterSex> selected) {
  final ordered = [
    for (final sex in CharacterSex.values)
      if (selected.contains(sex)) sex,
  ];

  final combinations = <SexCombination>[];
  for (var i = 0; i < ordered.length; i++) {
    for (var j = i; j < ordered.length; j++) {
      combinations.add(SexCombination(first: ordered[i], second: ordered[j]));
    }
  }
  return combinations;
}

/// Character count tags for e621 uploads.
enum CharacterCount {
  solo(label: 'Solo', tag: 'solo'),
  duo(label: 'Duo', tag: 'duo'),
  trio(label: 'Trio', tag: 'trio'),
  group(label: 'Group', tag: 'group'),
  zeroPictured(label: 'Zero Pictured', tag: 'zero_pictured');

  const CharacterCount({required this.label, required this.tag});

  final String label;
  final String tag;
}

/// Body type tags for e621 uploads.
enum BodyType {
  anthro(label: 'Anthro', tag: 'anthro'),
  feral(label: 'Feral', tag: 'feral'),
  humanoid(label: 'Humanoid', tag: 'humanoid'),
  human(label: 'Human', tag: 'human'),
  taur(label: 'Taur', tag: 'taur');

  const BodyType({required this.label, required this.tag});

  final String label;
  final String tag;
}
