-- Make sure signed-in users can reach the tables and functions through the
-- API. Supabase usually grants this by default; this makes it explicit.
-- Row level security still decides which rows each user sees.
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant execute on function public.preview_khatma(text), public.join_khatma(text) to authenticated;
