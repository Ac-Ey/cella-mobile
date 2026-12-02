/// One `incidents` row as the student app reads it.
class IncidentReport {
  const IncidentReport({this.status, this.assignedUnit, this.dispatchedAt});

  final String? status;
  final String? assignedUnit;

  /// Set when `dispatched_at` is present. A blank value stays null.
  final DateTime? dispatchedAt;

  factory IncidentReport.fromMap(Map<String, dynamic> row) {
    return IncidentReport(
      status: _text(row['status']),
      assignedUnit: _text(row['assigned_unit'] ?? row['assignedUnit']),
      dispatchedAt: _time(row['dispatched_at'] ?? row['dispatchedAt']),
    );
  }

  static String? _text(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return null;
    return text;
  }

  static DateTime? _time(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    final text = value.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return null;
    return DateTime.tryParse(text);
  }
}
