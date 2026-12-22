// ============================================================
// PASTE YOUR SUPABASE DETAILS HERE
// Supabase Dashboard -> Project Settings -> API
//   Project URL      -> kSupabaseUrl
//   anon public key  -> kSupabaseAnonKey
// (Use the anon key. NEVER put the service_role key in the app.)
// ============================================================
const String kSupabaseUrl = 'https://jvwvpivnefcjdyovvkpx.supabase.co';
const String kSupabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imp2d3ZwaXZuZWZjamR5b3Z2a3B4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTE1MjI2ODAsImV4cCI6MjEwNzA5ODY4MH0.Car8LYewcaw-gmQrbCLY7xIgVa2JRx4JqTKZdoMH8P4';
bool get isConfigured =>
    kSupabaseUrl.startsWith('https://') && !kSupabaseAnonKey.startsWith('YOUR_');
const String kOAuthRedirect = 'io.supabase.habitbuddy://login-callback/';
