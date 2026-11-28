# Cella mobile architecture

Student app for UiTM Perlis. The phone reads and writes Supabase under Row Level Security (`auth.uid()`). The Command Center at [cellasafe.dev](https://cellasafe.dev) updates the same rows. Screens listen with Supabase Realtime streams, so a dispatch or a resolve appears without a manual refresh.

Widget files under `lib/widgets/` are parts of the screen that owns their state. Behavior matches the screen they were split from.

## Screens

| Screen | Role | Supabase |
| --- | --- | --- |
| Splash | Restores the session and routes to onboarding or the tab shell | Auth session, `profiles.has_seen_onboarding` |
| Welcome / Login / Sign up | Account entry | Auth, `profiles` |
| Home | SOS, Safe Walk, campus status, report status | `system_status` id `1`, `patrol_units`, `incidents`, `safe_walks`, `recent_alerts` |
| Campus map | Geofence circles, dispatched patrol pins, 15-minute dwell monitor | `campus_zones`, `patrol_units`, `loitering_logs` |
| Report | Files a campus incident | `incidents` insert, status `pending` |
| Report History | Live stepper for the signed-in user's reports | `incidents` stream |
| Session | Profile, preferences, report-history entry | `profiles`, `incidents`, `safe_walks` |

## Widgets

| Module | What it does |
| --- | --- |
| `lib/widgets/home/campus_status_card.dart` | Patrol count and the 2×2 status grid. Count is dispatched units, then `system_status.active_patrols`. |
| `lib/widgets/home/dispatch_tracker_card.dart` | Report Status tile. `dispatched` shows En Route and `assigned_unit`. `resolved` shows Closed. |
| `lib/widgets/home/quick_actions.dart` | Security call sheet, Safe Walk, and peer help. |
| `lib/widgets/map/campus_map_layers.dart` | Geofence circles plus patrol markers. Markers require `patrol_units.status == 'dispatched'`. |
| `lib/widgets/map/map_chrome.dart` | Map style control, student pin, and patrol pin. |
| `lib/widgets/report/sos_hold_button.dart` | 2-second hold. Early release cancels. Completion inserts an SOS `incidents` row and plays the siren. |
| `lib/widgets/report/incident_form.dart` | Category, details, and success steps for a normal report. |
| `lib/widgets/session/safe_walk_sheet.dart` | Destination chips and slide-to-start. Writes `safe_walks`. |
| `lib/widgets/session/loitering_monitor.dart` | 5 m dwell, 20-second wellness check, 15-minute `loitering_logs` insert. |

## Realtime

Home listens to `system_status` (`id = 1`) and `patrol_units`. The badge is **CAMPUS SECURE** or **PATROL EN ROUTE**. The patrol tile counts rows whose status is `dispatched`.

Home and Report History stream `incidents` for the current user. The Command Center sets `status` to `dispatched` or `resolved` and fills `assigned_unit` and `dispatched_at`.

The map streams `campus_zones` and `patrol_units`. Standby units are not drawn. Zero dispatched units means zero patrol pins. Zone circles stay visible.

## Defense points

- **SOS hold.** A 2-second ring and a heavy haptic gate the alert. A short tap does not insert a row.
- **Dispatch on the phone.** The student sees En Route and the unit name as soon as cellasafe.dev writes the incident. The map shows that unit only while it is dispatched.
- **Geofence.** Entering a `campus_zones` circle vibrates and asks the student to acknowledge. Standing still starts a wellness check. Fifteen minutes inside the same zone writes `loitering_logs`.
- **RLS.** Inserts and streams use `auth.uid()` as `user_id`. The phone does not read another student's incidents.
- **Safe Walk.** The walk does not start until the slide passes 85%. The row is `pending` until the Command Center acts.

`lib/loitering_engine.dart` is not started from `main`. The live dwell monitor is the map timer above.
