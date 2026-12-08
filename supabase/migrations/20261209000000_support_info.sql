-- Where people can send a donation to support the app. One row, edited by
-- the app owner in the Supabase Table Editor; anyone (even before signing
-- in) can read it. An empty value hides that way of paying, and while all
-- three are empty the app shows no donation card at all.
create table public.support_info (
  id int primary key default 1 check (id = 1),
  -- InstaPay address (name@instapay) or payment link (https://ipn.eg/...).
  instapay text not null default '',
  -- Vodafone Cash wallet number.
  vodafone_cash text not null default '',
  -- PayPal link (https://paypal.me/...).
  paypal text not null default ''
);
insert into public.support_info (id) values (1);

alter table public.support_info enable row level security;
create policy "anyone can read support info" on public.support_info
  for select to anon, authenticated using (true);
-- Only the owner changes it, from the dashboard.
revoke insert, update, delete, truncate on public.support_info from anon, authenticated;
