import 'package:supabase_flutter/supabase_flutter.dart';

import 'campus_identity.dart';

/// Creates the signed-in user's `profiles` row when signup did not.
///
/// Incident inserts reference `profiles.id`, so a missing row raises
/// PostgreSQL 23503.
Future<void> ensureCurrentUserProfile() async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return;

  final existing = await Supabase.instance.client
      .from('profiles')
      .select('id')
      .eq('id', user.id)
      .maybeSingle();
  if (existing != null) return;

  final metadata = user.userMetadata ?? const <String, dynamic>{};
  String? metadataText(String key) {
    final value = metadata[key]?.toString().trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  final staff = isStaffAccount(role: metadataText('role'), email: user.email);
  final row = <String, dynamic>{
    'id': user.id,
    'full_name': metadataText('full_name') ?? (staff ? 'Staff' : 'Student'),
    'role': staff ? 'staff' : 'student',
  };
  final studentId = metadataText('student_id');
  final staffId = metadataText('staff_id');
  final phone = metadataText('phone_number');
  if (studentId != null) row['student_id'] = studentId;
  if (staffId != null) row['staff_id'] = staffId;
  if (phone != null) row['phone_number'] = phone;
  await _upsertProfile(row);
}

/// Name and campus id copied onto an incident. The number is stored in
/// `incidents.student_id`, which the Command Center already reads. Staff
/// accounts send `staff_id` (or the older id column) so the badge can
/// label it as a Staff ID.
Future<Map<String, dynamic>> currentIncidentReporterFields() async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return const {};

  Map<String, dynamic>? profile;
  try {
    profile = await Supabase.instance.client
        .from('profiles')
        .select('full_name, role, student_id, staff_id')
        .eq('id', user.id)
        .maybeSingle();
  } catch (_) {
    try {
      profile = await Supabase.instance.client
          .from('profiles')
          .select('full_name, role, student_id')
          .eq('id', user.id)
          .maybeSingle();
    } catch (_) {}
  }

  final staff = isStaffAccount(
    role: profile?['role']?.toString(),
    email: user.email,
  );
  final studentId = campusIdText(profile?['student_id']);
  final staffId = preferredCampusId(
    staff: staff,
    studentId: studentId,
    staffId: profile?['staff_id']?.toString(),
  );
  final name = campusIdText(profile?['full_name']);
  final campusId = staff ? staffId : studentId;
  return {'reporter_name': ?name, 'student_id': ?campusId};
}

Future<void> _upsertProfile(Map<String, dynamic> row) async {
  try {
    await Supabase.instance.client.from('profiles').upsert(row);
  } on PostgrestException catch (error) {
    if (!error.message.toLowerCase().contains('staff_id')) rethrow;
    final fallback = Map<String, dynamic>.from(row)..remove('staff_id');
    final staffId = campusIdText(row['staff_id']);
    if (staffId != null && campusIdText(fallback['student_id']) == null) {
      fallback['student_id'] = staffId;
    }
    await Supabase.instance.client.from('profiles').upsert(fallback);
  }
}

/// Whether this account has finished the welcome flow.
///
/// A missing profile is created first, so the default `false` applies.
Future<bool> currentUserHasSeenOnboarding() async {
  final supabase = Supabase.instance.client;
  final userId = supabase.auth.currentUser?.id;
  if (userId == null) return false;

  await ensureCurrentUserProfile();
  final profile = await supabase
      .from('profiles')
      .select('has_seen_onboarding')
      .eq('id', userId)
      .single();
  return profile['has_seen_onboarding'] == true;
}
