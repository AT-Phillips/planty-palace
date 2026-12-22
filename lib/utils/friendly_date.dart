const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Jul 10", or "Jul 10, 2025" when it wasn't this year.
String friendlyDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final day = '${_months[d.month - 1]} ${d.day}';
  return d.year == DateTime.now().year ? day : '$day, ${d.year}';
}
