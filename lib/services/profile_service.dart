import 'package:supabase_flutter/supabase_flutter.dart';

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

  final row = <String, dynamic>{
    'id': user.id,
    'full_name': metadataText('full_name') ?? 'Student',
    'role': metadataText('role') ?? 'student',
  };
  final studentId = metadataText('student_id');
  final phone = metadataText('phone_number');
  if (studentId != null) row['student_id'] = studentId;
  if (phone != null) row['phone_number'] = phone;
  await Supabase.instance.client.from('profiles').upsert(row);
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
