drop policy if exists "customers read own accounts" on public.accounts;
drop policy if exists "staff read all accounts" on public.accounts;
create policy "read accounts by owner or authorized staff" on public.accounts
for select to authenticated
using ((select auth.uid()) = user_id or current_staff_role() = any(array['admin','compliance','support']::text[]));
drop policy if exists "customers read own applications" on public.customer_applications;
drop policy if exists "staff read all applications" on public.customer_applications;
create policy "read applications by owner or authorized staff" on public.customer_applications
for select to authenticated
using ((select auth.uid()) = user_id or current_staff_role() = any(array['admin','compliance','support']::text[]));
drop policy if exists "customers read own kyc metadata" on public.kyc_documents;
drop policy if exists "staff read all kyc metadata" on public.kyc_documents;
create policy "read kyc metadata by owner or authorized staff" on public.kyc_documents
for select to authenticated
using ((select auth.uid()) = user_id or current_staff_role() = any(array['admin','compliance','support']::text[]));
drop policy if exists "customers read own ledger entries" on public.ledger_entries;
drop policy if exists "staff read all ledger entries" on public.ledger_entries;
create policy "read ledger entries by owner or authorized staff" on public.ledger_entries
for select to authenticated
using (exists(select 1 from public.accounts a where a.id=ledger_entries.account_id and a.user_id=(select auth.uid())) or current_staff_role() = any(array['admin','compliance','support']::text[]));
drop policy if exists "customers read own profile" on public.profiles;
drop policy if exists "staff read all profiles" on public.profiles;
create policy "read profiles by owner or authorized staff" on public.profiles
for select to authenticated
using ((select auth.uid()) = id or current_staff_role() = any(array['admin','compliance','support']::text[]));
drop policy if exists "customers read own transactions" on public.transactions;
drop policy if exists "staff read all transactions" on public.transactions;
create policy "read transactions by owner or authorized staff" on public.transactions
for select to authenticated
using ((select auth.uid()) = user_id or current_staff_role() = any(array['admin','compliance','support']::text[]));
drop policy if exists "users view own private kyc files" on storage.objects;
drop policy if exists "staff read private kyc files" on storage.objects;
create policy "read private kyc files by owner or compliance staff" on storage.objects
for select to authenticated
using (bucket_id='kyc-private' and ((storage.foldername(name))[1]=(select auth.uid())::text or current_staff_role() = any(array['admin','compliance']::text[])));
