create table if not exists public.beneficiaries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  account_id uuid not null references public.accounts(id) on delete restrict,
  nickname text not null check (char_length(trim(nickname)) between 2 and 40),
  created_at timestamptz not null default now(),
  unique (user_id, account_id)
);
alter table public.beneficiaries enable row level security;
grant select, delete on public.beneficiaries to authenticated;
create policy "customers read own beneficiaries" on public.beneficiaries
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "customers delete own beneficiaries" on public.beneficiaries
  for delete to authenticated using ((select auth.uid()) = user_id);

create table if not exists public.test_transfers (
  id uuid primary key default gen_random_uuid(),
  sender_user_id uuid not null references auth.users(id),
  recipient_user_id uuid not null references auth.users(id),
  sender_account_id uuid not null references public.accounts(id),
  recipient_account_id uuid not null references public.accounts(id),
  sender_transaction_id uuid not null references public.transactions(id),
  recipient_transaction_id uuid not null references public.transactions(id),
  amount_cents bigint not null check (amount_cents > 0),
  currency char(3) not null default 'USD' check (currency = 'USD'),
  description text,
  environment text not null default 'test' check (environment = 'test'),
  created_at timestamptz not null default now(),
  check (sender_account_id <> recipient_account_id)
);
create index if not exists idx_test_transfers_sender_created on public.test_transfers(sender_user_id, created_at desc);
create index if not exists idx_test_transfers_recipient_created on public.test_transfers(recipient_user_id, created_at desc);
alter table public.test_transfers enable row level security;
grant select on public.test_transfers to authenticated;
create policy "participants read own test transfers" on public.test_transfers
  for select to authenticated
  using ((select auth.uid()) = sender_user_id or (select auth.uid()) = recipient_user_id);

create or replace function public.save_test_beneficiary(p_account_number text, p_nickname text)
returns uuid language plpgsql security definer set search_path = public, private, pg_temp as $function$
declare v_actor uuid := auth.uid(); v_account public.accounts%rowtype; v_id uuid;
begin
  if v_actor is null then raise exception 'Sign in required'; end if;
  if p_nickname is null or char_length(trim(p_nickname)) not between 2 and 40 then raise exception 'Nickname must be between 2 and 40 characters'; end if;
  select * into v_account from public.accounts where account_number = upper(trim(p_account_number)) and account_status = 'active' limit 1;
  if not found then raise exception 'Active test account not found'; end if;
  if v_account.user_id = v_actor then raise exception 'Choose another customer account'; end if;
  insert into public.beneficiaries(user_id, account_id, nickname) values(v_actor, v_account.id, trim(p_nickname))
  on conflict(user_id, account_id) do update set nickname = excluded.nickname returning id into v_id;
  insert into public.audit_logs(actor_user_id, action, target_type, target_id, metadata)
  values(v_actor, 'TEST_BENEFICIARY_SAVED', 'beneficiary', v_id, jsonb_build_object('nickname', trim(p_nickname)));
  return v_id;
end; $function$;

create or replace function public.submit_test_transfer(p_beneficiary_id uuid, p_amount_cents bigint, p_description text default 'Internal test transfer')
returns uuid language plpgsql security definer set search_path = public, private, pg_temp as $function$
declare
  v_actor uuid := auth.uid(); v_beneficiary public.beneficiaries%rowtype;
  v_sender public.accounts%rowtype; v_recipient public.accounts%rowtype;
  v_transfer_id uuid := gen_random_uuid(); v_sender_tx uuid := gen_random_uuid(); v_recipient_tx uuid := gen_random_uuid();
  v_sender_ref text := 'TEST-OUT-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,14));
  v_recipient_ref text := 'TEST-IN-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,14));
  v_memo text := left(coalesce(nullif(trim(p_description), ''), 'Internal test transfer'), 140);
begin
  if v_actor is null then raise exception 'Sign in required'; end if;
  if p_amount_cents is null or p_amount_cents <= 0 or p_amount_cents > 100000000 then raise exception 'Transfer amount must be between $0.01 and $1,000,000.00'; end if;
  select * into v_beneficiary from public.beneficiaries where id = p_beneficiary_id and user_id = v_actor;
  if not found then raise exception 'Saved beneficiary not found'; end if;
  select * into v_sender from public.accounts where user_id = v_actor and account_status = 'active' order by created_at asc limit 1;
  if not found then raise exception 'No active source account available'; end if;
  if v_sender.id = v_beneficiary.account_id then raise exception 'Cannot transfer to the same account'; end if;
  perform 1 from public.accounts where id in (v_sender.id, v_beneficiary.account_id) order by id for update;
  select * into v_sender from public.accounts where id = v_sender.id;
  select * into v_recipient from public.accounts where id = v_beneficiary.account_id and account_status = 'active';
  if not found then raise exception 'Beneficiary account is no longer active'; end if;
  if v_sender.account_status <> 'active' then raise exception 'Source account is not active'; end if;
  if v_sender.balance_cents < p_amount_cents then raise exception 'Insufficient test balance'; end if;
  insert into public.transactions(id,account_id,user_id,transaction_type,amount_cents,currency,status,environment,reference,description,processed_at,processed_by) values
    (v_sender_tx,v_sender.id,v_actor,'transfer',p_amount_cents,'USD','approved','test',v_sender_ref,'Test transfer to '||v_beneficiary.nickname||': '||v_memo,now(),v_actor),
    (v_recipient_tx,v_recipient.id,v_recipient.user_id,'transfer',p_amount_cents,'USD','approved','test',v_recipient_ref,'Test transfer received: '||v_memo,now(),v_actor);
  insert into public.ledger_entries(account_id,transaction_id,entry_type,amount_cents,memo) values
    (v_sender.id,v_sender_tx,'debit',p_amount_cents,'Test transfer to '||v_beneficiary.nickname),
    (v_recipient.id,v_recipient_tx,'credit',p_amount_cents,'Test transfer received');
  update public.accounts set balance_cents=balance_cents-p_amount_cents where id=v_sender.id;
  update public.accounts set balance_cents=balance_cents+p_amount_cents where id=v_recipient.id;
  insert into public.test_transfers(id,sender_user_id,recipient_user_id,sender_account_id,recipient_account_id,sender_transaction_id,recipient_transaction_id,amount_cents,description)
  values(v_transfer_id,v_actor,v_recipient.user_id,v_sender.id,v_recipient.id,v_sender_tx,v_recipient_tx,p_amount_cents,v_memo);
  insert into public.audit_logs(actor_user_id,action,target_type,target_id,metadata)
  values(v_actor,'TEST_TRANSFER_POSTED','test_transfer',v_transfer_id,jsonb_build_object('amount_cents',p_amount_cents,'sender_transaction_id',v_sender_tx,'recipient_transaction_id',v_recipient_tx));
  return v_transfer_id;
end; $function$;

create or replace function public.admin_set_account_status(p_account_id uuid, p_status text)
returns void language plpgsql security definer set search_path = public, private, pg_temp as $function$
declare v_actor uuid := auth.uid();
begin
  if v_actor is null or not exists(select 1 from private.staff_members where user_id=v_actor and staff_role='admin') then raise exception 'Administrator access required'; end if;
  if p_status not in ('active','frozen') then raise exception 'Only active or frozen status is supported'; end if;
  update public.accounts set account_status=p_status where id=p_account_id;
  if not found then raise exception 'Account not found'; end if;
  insert into public.audit_logs(actor_user_id,action,target_type,target_id,metadata) values(v_actor,'TEST_ACCOUNT_STATUS_CHANGED','account',p_account_id,jsonb_build_object('status',p_status));
end; $function$;

revoke all on function public.save_test_beneficiary(text,text) from public, anon;
revoke all on function public.submit_test_transfer(uuid,bigint,text) from public, anon;
revoke all on function public.admin_set_account_status(uuid,text) from public, anon;
grant execute on function public.save_test_beneficiary(text,text) to authenticated;
grant execute on function public.submit_test_transfer(uuid,bigint,text) to authenticated;
grant execute on function public.admin_set_account_status(uuid,text) to authenticated;
