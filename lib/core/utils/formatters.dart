const weekdayNames = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Calendar date as yyyymmdd. The same formula is used in firestore.rules.
int dayKeyOf(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

DateTime dateOfKey(int key) => DateTime.utc(key ~/ 10000, key ~/ 100 % 100, key % 100);

String formatDayKey(int key) {
  final d = dateOfKey(key);
  return '${weekdayNames[d.weekday]}, ${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// Minutes after midnight -> "09:15 AM".
String formatMinute(int minute) {
  final h = minute ~/ 60, m = minute % 60;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '${h12.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

/// "HH:mm" (24 h) -> minutes, or null.
int? parseTime(String text) {
  final match = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(text.trim());
  if (match == null) return null;
  return int.parse(match[1]!) * 60 + int.parse(match[2]!);
}

String toTimeInput(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

String slugify(String name) => name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
