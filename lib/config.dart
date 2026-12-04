/// true: real accounts and data in Supabase (see lib/data/repositories/supabase.dart).
/// false: the offline demo with in-memory data and the demo login.
const kUseSupabase = true;

/// Show the demo login and reset-code hints only in the offline demo.
const kShowDemoHints = !kUseSupabase;
