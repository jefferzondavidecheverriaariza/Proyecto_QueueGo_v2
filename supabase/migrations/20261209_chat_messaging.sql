begin;

create table if not exists public.chat_threads (
  id                 uuid primary key default gen_random_uuid(),
  kind               text not null check (kind in ('service', 'support')),
  service_request_id uuid references public.service_requests(id) on delete cascade,
  requester_id       uuid references public.profiles(id) on delete cascade,
  courier_id         uuid references public.profiles(id) on delete cascade,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  check (
    (kind = 'service' and service_request_id is not null
      and requester_id is not null)
    or
    (kind = 'support' and service_request_id is null
      and requester_id is null and courier_id is not null)
  )
);

create unique index if not exists uq_chat_threads_service_request
  on public.chat_threads (service_request_id) where kind = 'service';
create unique index if not exists uq_chat_threads_courier_support
  on public.chat_threads (courier_id) where kind = 'support';
create index if not exists idx_chat_threads_updated
  on public.chat_threads (updated_at desc);

alter table public.notifications
  add column if not exists conversation_id uuid
  references public.chat_threads(id) on delete cascade;
create index if not exists idx_notifications_conversation
  on public.notifications (conversation_id)
  where conversation_id is not null;

create table if not exists public.chat_messages (
  id          uuid primary key default gen_random_uuid(),
  thread_id   uuid not null references public.chat_threads(id) on delete cascade,
  sender_id   uuid not null references public.profiles(id) on delete cascade,
  sender_name text not null,
  body        text not null check (char_length(body) between 1 and 2000),
  created_at  timestamptz not null default now()
);
create index if not exists idx_chat_messages_thread_created
  on public.chat_messages (thread_id, created_at);

create table if not exists public.chat_thread_reads (
  thread_id    uuid not null references public.chat_threads(id) on delete cascade,
  user_id      uuid not null references public.profiles(id) on delete cascade,
  last_read_at timestamptz not null default now(),
  primary key (thread_id, user_id)
);

alter table public.chat_threads enable row level security;
alter table public.chat_messages enable row level security;
alter table public.chat_thread_reads enable row level security;

revoke all on public.chat_threads, public.chat_messages,
  public.chat_thread_reads from anon, authenticated;
grant select on public.chat_threads, public.chat_messages,
  public.chat_thread_reads to authenticated;

create or replace function public.qg_can_access_chat(
  p_thread_id uuid,
  p_for_sending boolean default false
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.chat_threads t
    where t.id = p_thread_id
      and (
        (
          t.kind = 'support'
          and (t.courier_id = auth.uid() or public.is_central())
        )
        or
        (
          t.kind = 'service'
          and (
            (
              not p_for_sending
              and (
                t.requester_id = auth.uid()
                or (
                  t.courier_id = auth.uid()
                  and (
                    not exists (
                      select 1
                      from public.service_request_assignments a
                      where a.service_request_id = t.service_request_id
                        and a.active
                    )
                    or exists (
                      select 1
                      from public.service_request_assignments a
                      where a.service_request_id = t.service_request_id
                        and a.active
                        and public.qg_courier_user(a.courier_id) = auth.uid()
                    )
                  )
                )
                or exists (
                  select 1
                  from public.service_request_assignments a
                  where a.service_request_id = t.service_request_id
                    and a.active
                    and public.qg_courier_user(a.courier_id) = auth.uid()
                )
              )
            )
            or
            (
              p_for_sending
              and exists (
                select 1
                from public.service_requests r
                where r.id = t.service_request_id
                  and r.status not in ('completado', 'cancelado')
                  and (
                    r.requester_id = auth.uid()
                    or exists (
                      select 1
                      from public.service_request_assignments a
                      where a.service_request_id = r.id
                        and public.qg_courier_user(a.courier_id) = auth.uid()
                        and a.active
                    )
                  )
              )
            )
          )
        )
      )
  );
$$;

revoke all on function public.qg_can_access_chat(uuid, boolean)
  from public, anon;
grant execute on function public.qg_can_access_chat(uuid, boolean)
  to authenticated;

drop policy if exists chat_threads_select_participant on public.chat_threads;
create policy chat_threads_select_participant on public.chat_threads
  for select to authenticated
  using (public.qg_can_access_chat(id, false));

drop policy if exists chat_messages_select_participant on public.chat_messages;
create policy chat_messages_select_participant on public.chat_messages
  for select to authenticated
  using (public.qg_can_access_chat(thread_id, false));

drop policy if exists chat_thread_reads_select_own on public.chat_thread_reads;
create policy chat_thread_reads_select_own on public.chat_thread_reads
  for select to authenticated
  using (user_id = auth.uid());

create or replace function public.qg_open_service_chat(p_request_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_requester uuid;
  v_courier uuid;
  v_thread_id uuid;
begin
  select requester_id into v_requester
  from public.service_requests
  where id = p_request_id;
  if not found then
    raise exception 'No se encontró el servicio.';
  end if;

  select public.qg_courier_user(courier_id) into v_courier
  from public.service_request_assignments
  where service_request_id = p_request_id
  order by active desc, assigned_at desc
  limit 1;

  if v_requester <> auth.uid()
     and not exists (
       select 1 from public.service_request_assignments
       where service_request_id = p_request_id
         and public.qg_courier_user(courier_id) = auth.uid()
         and active
     ) then
    raise exception 'No tienes acceso al chat de este servicio.'
      using errcode = '42501';
  end if;

  insert into public.chat_threads (
    kind, service_request_id, requester_id, courier_id
  )
  values ('service', p_request_id, v_requester, v_courier)
  on conflict (service_request_id) where kind = 'service'
  do update set courier_id = coalesce(
    excluded.courier_id,
    public.chat_threads.courier_id
  )
  returning id into v_thread_id;

  return v_thread_id;
end;
$$;

create or replace function public.qg_open_central_chat()
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_thread_id uuid;
begin
  if not exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'repartidor'
  ) then
    raise exception 'El chat de soporte está disponible para repartidores.'
      using errcode = '42501';
  end if;

  insert into public.chat_threads (kind, courier_id)
  values ('support', auth.uid())
  on conflict (courier_id) where kind = 'support'
  do update set updated_at = public.chat_threads.updated_at
  returning id into v_thread_id;

  return v_thread_id;
end;
$$;

create or replace function public.qg_central_open_courier_chat(
  p_courier_profile_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_thread_id uuid;
  v_courier_id uuid;
begin
  if not public.is_central() then
    raise exception 'Solo Central puede iniciar un chat con repartidores.'
      using errcode = '42501';
  end if;
  select user_id into v_courier_id
  from public.courier_profiles
  where id = p_courier_profile_id;
  if not found or not exists (
    select 1 from public.profiles
    where id = v_courier_id and role = 'repartidor'
  ) then
    raise exception 'No se encontró el repartidor.';
  end if;

  insert into public.chat_threads (kind, courier_id)
  values ('support', v_courier_id)
  on conflict (courier_id) where kind = 'support'
  do update set updated_at = public.chat_threads.updated_at
  returning id into v_thread_id;

  return v_thread_id;
end;
$$;

create or replace function public.qg_central_chat_inbox()
returns table (
  thread_id uuid,
  courier_id uuid,
  courier_name text,
  updated_at timestamptz,
  unread_count bigint
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_central() then
    raise exception 'No tienes permiso para ver la bandeja de Central.'
      using errcode = '42501';
  end if;

  return query
  select
    t.id,
    t.courier_id,
    p.full_name,
    t.updated_at,
    (
      select count(*)
      from public.chat_messages m
      left join public.chat_thread_reads r
        on r.thread_id = t.id and r.user_id = auth.uid()
      where m.thread_id = t.id
        and m.sender_id <> auth.uid()
        and m.created_at > coalesce(r.last_read_at, '-infinity'::timestamptz)
    )
  from public.chat_threads t
  join public.profiles p on p.id = t.courier_id
  where t.kind = 'support'
  order by t.updated_at desc;
end;
$$;

create or replace function public.qg_mark_chat_read(p_thread_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.qg_can_access_chat(p_thread_id, false) then
    raise exception 'No tienes acceso a esta conversación.'
      using errcode = '42501';
  end if;

  insert into public.chat_thread_reads (thread_id, user_id, last_read_at)
  values (p_thread_id, auth.uid(), now())
  on conflict (thread_id, user_id)
  do update set last_read_at = excluded.last_read_at;
end;
$$;

create or replace function public.qg_chat_unread_count()
returns bigint
language sql
stable
security definer
set search_path = public
as $$
  select count(*)
  from public.chat_messages m
join public.chat_threads t on t.id = m.thread_id
left join public.service_requests sr
  on sr.id = t.service_request_id
  left join public.chat_thread_reads r
    on r.thread_id = m.thread_id and r.user_id = auth.uid()
  where m.sender_id <> auth.uid()
    and m.created_at > coalesce(r.last_read_at, '-infinity'::timestamptz)
  and (t.kind = 'support' or sr.status not in ('completado', 'cancelado'))
    and public.qg_can_access_chat(m.thread_id, false);
$$;

create or replace function public.qg_send_chat_message(
  p_thread_id uuid,
  p_body text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_name text;
  v_message public.chat_messages;
begin
  if char_length(btrim(coalesce(p_body, ''))) not between 1 and 2000 then
    raise exception 'El mensaje debe tener entre 1 y 2000 caracteres.';
  end if;
  if not public.qg_can_access_chat(p_thread_id, true) then
    raise exception 'No puedes enviar mensajes en esta conversación.'
      using errcode = '42501';
  end if;

  select full_name into v_name from public.profiles where id = auth.uid();
  insert into public.chat_messages (thread_id, sender_id, sender_name, body)
  values (p_thread_id, auth.uid(), coalesce(nullif(btrim(v_name), ''), 'Usuario'),
    btrim(p_body))
  returning * into v_message;

  return to_jsonb(v_message);
end;
$$;

create or replace function public.qg_notify_chat_message()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_thread public.chat_threads;
  v_recipient uuid;
begin
  update public.chat_threads
  set updated_at = new.created_at
  where id = new.thread_id
  returning * into v_thread;

  if v_thread.kind = 'support' then
    if new.sender_id = v_thread.courier_id then
      insert into public.notifications (
        user_id, title, body, type, conversation_id
      )
      select p.id, 'Mensaje de un repartidor',
        'Hay un nuevo mensaje en el chat con Central.',
        'chat_message', v_thread.id
      from public.profiles p
      where p.role = 'central' and p.active and p.id <> new.sender_id;
    else
      insert into public.notifications (
        user_id, title, body, type, conversation_id
      )
      values (
        v_thread.courier_id, 'Mensaje de Central',
        'Tienes un nuevo mensaje de Central.',
        'chat_message', v_thread.id
      );
    end if;
  else
    if new.sender_id = v_thread.requester_id then
      select public.qg_courier_user(a.courier_id) into v_recipient
      from public.service_request_assignments a
      where a.service_request_id = v_thread.service_request_id and a.active
      order by a.assigned_at desc
      limit 1;
    else
      v_recipient := v_thread.requester_id;
    end if;

    if v_recipient is not null and v_recipient <> new.sender_id then
      insert into public.notifications (
        user_id, title, body, type, service_request_id, conversation_id
      )
      values (
        v_recipient, 'Nuevo mensaje del servicio',
        'Tienes un nuevo mensaje sobre tu servicio.',
        'chat_message', v_thread.service_request_id, v_thread.id
      );
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_qg_notify_chat_message on public.chat_messages;
create trigger trg_qg_notify_chat_message
  after insert on public.chat_messages
  for each row execute function public.qg_notify_chat_message();

revoke all on function public.qg_open_service_chat(uuid) from public, anon;
grant execute on function public.qg_open_service_chat(uuid) to authenticated;
revoke all on function public.qg_open_central_chat() from public, anon;
grant execute on function public.qg_open_central_chat() to authenticated;
revoke all on function public.qg_central_open_courier_chat(uuid)
  from public, anon;
grant execute on function public.qg_central_open_courier_chat(uuid)
  to authenticated;
revoke all on function public.qg_central_chat_inbox() from public, anon;
grant execute on function public.qg_central_chat_inbox() to authenticated;
revoke all on function public.qg_mark_chat_read(uuid) from public, anon;
grant execute on function public.qg_mark_chat_read(uuid) to authenticated;
revoke all on function public.qg_chat_unread_count() from public, anon;
grant execute on function public.qg_chat_unread_count() to authenticated;
revoke all on function public.qg_send_chat_message(uuid, text) from public, anon;
grant execute on function public.qg_send_chat_message(uuid, text)
  to authenticated;
revoke all on function public.qg_notify_chat_message() from public, anon,
  authenticated;

do $$
begin
  alter publication supabase_realtime add table public.chat_messages;
exception
  when duplicate_object then null;
end
$$;

commit;
