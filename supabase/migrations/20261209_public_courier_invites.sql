create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_role text := coalesce(nullif(v_meta ->> 'role', ''), 'cliente');
begin
  if v_role = 'repartidor' and new.invited_at is null then
    v_role := 'cliente';
  end if;

  if v_role not in ('cliente', 'negocio', 'repartidor') then
    v_role := 'cliente';
  end if;

  insert into public.profiles
    (id, email, full_name, document_type, document_number, phone, role, avatar_url)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(nullif(btrim(v_meta ->> 'full_name'), ''),
             nullif(btrim(v_meta ->> 'name'), ''),
             split_part(coalesce(new.email, ''), '@', 1)),
    nullif(v_meta ->> 'document_type', ''),
    nullif(v_meta ->> 'document_number', ''),
    nullif(v_meta ->> 'phone', ''),
    v_role,
    coalesce(nullif(v_meta ->> 'avatar_url', ''), nullif(v_meta ->> 'picture', ''))
  )
  on conflict (id) do nothing;

  return new;
end;
$$;
