create table public.arena_saves (
  user_id uuid primary key references auth.users(id) on delete cascade,
  state jsonb not null check (jsonb_typeof(state) = 'object' and octet_length(state::text) <= 1000000),
  version bigint not null check (version > 0),
  updated_at timestamptz not null default now()
);
create table public.arena_scores (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null check (char_length(nickname) between 2 and 16),
  rp integer not null check (rp between 0 and 999999),
  wins integer not null check (wins between 0 and 999999),
  updated_at timestamptz not null default now()
);
alter table public.arena_saves enable row level security;
alter table public.arena_scores enable row level security;
revoke all on public.arena_saves, public.arena_scores from anon, authenticated;
grant select, insert, update on public.arena_saves to authenticated;
grant select on public.arena_scores to anon, authenticated;
grant insert, update on public.arena_scores to authenticated;
create policy own_save_read on public.arena_saves for select to authenticated
  using ((select auth.uid()) = user_id);
create policy own_save_insert on public.arena_saves for insert to authenticated
  with check ((select auth.uid()) = user_id and coalesce((select auth.jwt())->'app_metadata'->>'arena_admin','false') <> 'true');
create policy own_save_update on public.arena_saves for update to authenticated
  using ((select auth.uid()) = user_id and coalesce((select auth.jwt())->'app_metadata'->>'arena_admin','false') <> 'true')
  with check ((select auth.uid()) = user_id and coalesce((select auth.jwt())->'app_metadata'->>'arena_admin','false') <> 'true');
create policy public_scores on public.arena_scores for select to anon, authenticated using (true);
create policy own_score_insert on public.arena_scores for insert to authenticated
  with check ((select auth.uid()) = user_id and coalesce((select auth.jwt())->'app_metadata'->>'arena_admin','false') <> 'true');
create policy own_score_update on public.arena_scores for update to authenticated
  using ((select auth.uid()) = user_id and coalesce((select auth.jwt())->'app_metadata'->>'arena_admin','false') <> 'true')
  with check ((select auth.uid()) = user_id and coalesce((select auth.jwt())->'app_metadata'->>'arena_admin','false') <> 'true');
create index arena_scores_rank_idx on public.arena_scores (rp desc, wins desc);

create function public.arena_save(p_state jsonb, p_name text, p_expected bigint)
returns bigint language plpgsql security invoker set search_path = '' as $$
declare
  uid uuid := auth.uid();
  next_version bigint;
  points integer := 0;
  wins_count integer := 0;
begin
  if uid is null or coalesce(auth.jwt()->'app_metadata'->>'arena_admin','false') = 'true' then
    raise exception 'account cannot write saves' using errcode = '42501';
  end if;
  if p_name !~ '^[a-zA-Z0-9가-힣_ -]{2,16}$' or p_name is null
     or p_state is null or jsonb_typeof(p_state) <> 'object'
     or octet_length(p_state::text) > 1000000 or p_expected < 0 or p_expected is null then
    raise exception 'invalid save' using errcode = '22023';
  end if;
  if coalesce(p_state->'rank'->>'rp','') ~ '^[0-9]{1,6}$' then points := (p_state->'rank'->>'rp')::integer; end if;
  if coalesce(p_state->'rank'->>'w','') ~ '^[0-9]{1,6}$' then wins_count := (p_state->'rank'->>'w')::integer; end if;
  if p_expected = 0 then
    insert into public.arena_saves(user_id,state,version) values(uid,p_state,1)
      on conflict (user_id) do nothing returning version into next_version;
  else
    update public.arena_saves set state=p_state, version=version+1, updated_at=now()
      where user_id=uid and version=p_expected returning version into next_version;
  end if;
  if next_version is null then raise exception 'save conflict' using errcode = '40001'; end if;
  insert into public.arena_scores(user_id,nickname,rp,wins,updated_at)
    values(uid,p_name,points,wins_count,now())
    on conflict (user_id) do update set nickname=excluded.nickname, rp=excluded.rp,
      wins=excluded.wins, updated_at=excluded.updated_at;
  return next_version;
end;
$$;
revoke all on function public.arena_save(jsonb,text,bigint) from public, anon;
grant execute on function public.arena_save(jsonb,text,bigint) to authenticated;

