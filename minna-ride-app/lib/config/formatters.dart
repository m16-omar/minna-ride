import 'package:intl/intl.dart';

final _naira = NumberFormat('#,##0');

String naira(num amount) => '₦${_naira.format(amount.round())}';

String shortDate(DateTime d) => DateFormat('d MMM, h:mm a').format(d.toLocal());

String dayLabel(DateTime d) => DateFormat('EEE').format(d.toLocal());

double toDouble(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
