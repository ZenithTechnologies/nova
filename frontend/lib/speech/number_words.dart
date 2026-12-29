const _small = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
  'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
  'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _tens = [
  '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', //
  'eighty', 'ninety',
];
const _scales = ['', 'thousand', 'million', 'billion'];
const _ordinals = {
  'one': 'first',
  'two': 'second',
  'three': 'third',
  'five': 'fifth',
  'eight': 'eighth',
  'nine': 'ninth',
  'twelve': 'twelfth',
};

/// Reads a number as words: `1,250` is one thousand two hundred fifty, `3.5`
/// is three point five, `2nd` is second. Very long numbers, and ones with a
/// leading zero, are read digit by digit.
List<String> numberToWords(String number) {
  final match = RegExp(
    r'^(\d[\d,]*)(?:\.(\d+))?(st|nd|rd|th)?$',
  ).firstMatch(number.toLowerCase());
  if (match == null) return const [];

  final whole = match[1]!.replaceAll(',', '');
  final readDigits =
      whole.length > 12 || (whole.length > 1 && whole.startsWith('0'));
  final words = readDigits ? _digits(whole) : _whole(int.parse(whole));
  if (match[2] case final decimals?) {
    words.addAll(['point', ..._digits(decimals)]);
  }
  if (match[3] != null) {
    final last = words.removeLast();
    words.add(
      _ordinals[last] ??
          (last.endsWith('y')
              ? '${last.substring(0, last.length - 1)}ieth'
              : '${last}th'),
    );
  }
  return words;
}

List<String> _digits(String digits) => [
  for (final digit in digits.split('')) _small[int.parse(digit)],
];

List<String> _whole(int number) {
  if (number == 0) return ['zero'];
  final words = <String>[];
  for (var scale = _scales.length - 1; scale >= 0; scale--) {
    var divisor = 1;
    for (var i = 0; i < scale; i++) {
      divisor *= 1000;
    }
    final group = number ~/ divisor % 1000;
    if (group == 0) continue;
    if (group >= 100) words.addAll([_small[group ~/ 100], 'hundred']);
    final rest = group % 100;
    if (rest >= 20) {
      words.add(_tens[rest ~/ 10]);
      if (rest % 10 > 0) words.add(_small[rest % 10]);
    } else if (rest > 0) {
      words.add(_small[rest]);
    }
    if (scale > 0) words.add(_scales[scale]);
  }
  return words;
}
