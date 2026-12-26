/// Dev configuration. The publishable key is public by design (RLS is the
/// guard, 02 §10) — real secrets (service role, FMP) never enter the app.
const kSupabaseUrl = 'https://ceoilctqdmuorfjeccyx.supabase.co';
const kSupabasePublishableKey = 'sb_publishable_ovn2VI5j5QtQcuQ8MNrM5A_VoNTRXWy';

/// Where the API lives: `--dart-define=MOAT_API=https://…` for a real build.
const kApiBaseUrl = String.fromEnvironment('MOAT_API', defaultValue: 'http://127.0.0.1:8000');

/// Local play against `backend.devserver`, which takes any token as the user.
/// Never set in a real build; the real API rejects such a token.
const kLocalPlay = bool.fromEnvironment('MOAT_LOCAL_PLAY');
