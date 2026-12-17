alter table public.beneficiaries add column if not exists account_number text, add column if not exists account_name text;
update public.beneficiaries b set account_number=a.account_number, account_name=a.account_name from public.accounts a where a.id=b.account_id;
alter table public.beneficiaries alter column account_number set not null;
alter table public.beneficiaries alter column account_name set not null;
create or replace function public.save_test_beneficiary(p_account_number text,p_nickname text)
returns uuid language plpgsql security definer set search_path=public,private,pg_temp as $function$
declare v_actor uuid:=auth.uid(); v_account public.accounts%rowtype; v_id uuid;
begin
 if v_actor is null then raise exception 'Sign in required'; end if;
 if p_nickname is null or char_length(trim(p_nickname)) not between 2 and 40 then raise exception 'Nickname must be between 2 and 40 characters'; end if;
 select * into v_account from public.accounts where account_number=upper(trim(p_account_number)) and account_status='active' limit 1;
 if not found then raise exception 'Active test account not found'; end if;
 if v_account.user_id=v_actor then raise exception 'Choose another customer account'; end if;
 insert into public.beneficiaries(user_id,account_id,nickname,account_number,account_name)
 values(v_actor,v_account.id,trim(p_nickname),v_account.account_number,v_account.account_name)
 on conflict(user_id,account_id) do update set nickname=excluded.nickname,account_number=excluded.account_number,account_name=excluded.account_name returning id into v_id;
 insert into public.audit_logs(actor_user_id,action,target_type,target_id,metadata) values(v_actor,'TEST_BENEFICIARY_SAVED','beneficiary',v_id,jsonb_build_object('nickname',trim(p_nickname)));
 return v_id;
end; $function$;
revoke all on function public.save_test_beneficiary(text,text) from public,anon;
grant execute on function public.save_test_beneficiary(text,text) to authenticated;
