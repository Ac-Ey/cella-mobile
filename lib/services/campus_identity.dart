/// UiTM campus role, decided from the profile and the email domain.
bool isStudentCampusEmail(String? email) {
  return email?.trim().toLowerCase().endsWith('@student.uitm.edu.my') ?? false;
}

/// `@uitm.edu.my`, excluding the student domain which also ends in that suffix.
bool isStaffCampusEmail(String? email) {
  final value = email?.trim().toLowerCase() ?? '';
  if (value.isEmpty || isStudentCampusEmail(value)) return false;
  return value.endsWith('@uitm.edu.my');
}

/// Staff when the profile says so, or when the email is a staff domain.
bool isStaffAccount({String? role, String? email}) {
  if (role?.trim().toLowerCase() == 'staff') return true;
  return isStaffCampusEmail(email);
}

String? campusIdText(Object? value) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty || text.toLowerCase() == 'null') return null;
  return text;
}

/// First non-empty id. Staff accounts try `staff_id` before older columns.
String? preferredCampusId({
  required bool staff,
  String? studentId,
  String? staffId,
}) {
  if (staff) return campusIdText(staffId) ?? campusIdText(studentId);
  return campusIdText(studentId);
}

/// Profile subtitle: `Staff · Staff ID #…` or `Student · Student ID #…`.
String campusIdentityLine({
  required String? role,
  required String? email,
  String? studentId,
  String? staffId,
}) {
  final staff = isStaffAccount(role: role, email: email);
  final id =
      preferredCampusId(staff: staff, studentId: studentId, staffId: staffId) ??
      'Not Set';
  if (staff) return 'Staff · Staff ID #$id';
  return 'Student · Student ID #$id';
}
