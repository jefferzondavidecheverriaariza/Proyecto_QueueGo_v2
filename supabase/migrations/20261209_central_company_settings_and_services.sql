begin;

create table if not exists public.central_company_settings (
  id boolean primary key default true check (id),
  legal_name text not null default '',
  nit text not null default '',
  address text not null default '',
  city text not null default '',
  phone text not null default '',
  email text not null default '',
  signer_name text not null default '',
  signer_title text not null default '',
  updated_at timestamptz not null default now()
);

alter table public.central_company_settings enable row level security;
revoke all on public.central_company_settings from anon, authenticated;

insert into public.central_company_settings (id)
values (true)
on conflict (id) do nothing;

create or replace function public.central_get_company_settings()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();
  return (
    select to_jsonb(settings)
    from public.central_company_settings settings
    where settings.id
  );
end;
$$;

create or replace function public.central_set_company_settings(
  p_legal_name text,
  p_nit text,
  p_address text,
  p_city text,
  p_phone text,
  p_email text,
  p_signer_name text,
  p_signer_title text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();

  if char_length(btrim(coalesce(p_legal_name, ''))) < 2
     or char_length(btrim(coalesce(p_nit, ''))) < 3
     or char_length(btrim(coalesce(p_city, ''))) < 2 then
    raise exception 'Completa el nombre legal, NIT y ciudad de la Central.';
  end if;

  if char_length(coalesce(p_address, '')) > 240
     or char_length(coalesce(p_phone, '')) > 40
     or char_length(coalesce(p_email, '')) > 160
     or char_length(coalesce(p_signer_name, '')) > 120
     or char_length(coalesce(p_signer_title, '')) > 120 then
    raise exception 'Uno de los datos de la Central es demasiado largo.';
  end if;

  update public.central_company_settings
     set legal_name = btrim(p_legal_name),
         nit = btrim(p_nit),
         address = btrim(coalesce(p_address, '')),
         city = btrim(p_city),
         phone = btrim(coalesce(p_phone, '')),
         email = btrim(coalesce(p_email, '')),
         signer_name = btrim(coalesce(p_signer_name, '')),
         signer_title = btrim(coalesce(p_signer_title, '')),
         updated_at = now()
   where id;

  if not found then
    raise exception 'No existe la configuración de la Central.';
  end if;
end;
$$;

create or replace function public.central_create_delivery_service(
  p_name text,
  p_description text,
  p_base_price numeric,
  p_price_per_km numeric,
  p_included_minutes int,
  p_extra_interval_minutes int,
  p_extra_interval_price numeric,
  p_is_active boolean default true
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
begin
  perform public.qg_require_central();

  if char_length(btrim(coalesce(p_name, ''))) < 2
     or p_base_price is null or p_base_price < 0
     or p_price_per_km is null or p_price_per_km < 0
     or p_included_minutes is null or p_included_minutes < 0
     or p_extra_interval_minutes is null or p_extra_interval_minutes < 0
     or p_extra_interval_price is null or p_extra_interval_price < 0
     or char_length(coalesce(p_description, '')) > 300 then
    raise exception 'Revisa el nombre, la descripción y las tarifas del servicio.';
  end if;

  if exists (
    select 1
    from public.delivery_services
    where lower(name) = lower(btrim(p_name))
  ) then
    raise exception 'Ya existe un servicio con ese nombre.';
  end if;

  insert into public.delivery_services (
    name,
    description,
    price_mode,
    base_price,
    price_per_km,
    included_minutes,
    extra_interval_minutes,
    extra_interval_price,
    is_active
  )
  values (
    btrim(p_name),
    nullif(btrim(coalesce(p_description, '')), ''),
    case
      when p_included_minutes > 0
       and p_extra_interval_minutes > 0
       and p_extra_interval_price > 0 then 'tiempo'
      else 'fijo'
    end,
    p_base_price,
    p_price_per_km,
    p_included_minutes,
    p_extra_interval_minutes,
    p_extra_interval_price,
    coalesce(p_is_active, true)
  )
  returning id into v_id;

  return v_id;
end;
$$;

create or replace function public.central_report_services(
  p_start timestamptz,
  p_end_exclusive timestamptz
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_result jsonb;
begin
  perform public.qg_require_central();

  if p_start is null
     or p_end_exclusive is null
     or p_end_exclusive <= p_start
     or p_end_exclusive - p_start > interval '10 years' then
    raise exception 'El periodo seleccionado no es válido.';
  end if;

  select coalesce(
    jsonb_agg(x.item order by x.created_at desc),
    '[]'::jsonb
  )
  into v_result
  from (
    select
      r.created_at,
      jsonb_build_object(
        'id', r.id,
        'service_name', ds.name,
        'status', r.status::text,
        'payment_status', r.payment_status::text,
        'payment_method', r.payment_method,
        'service_price', r.service_price,
        'distance_km', r.distance_km,
        'pickup_address', r.pickup_address,
        'delivery_address', r.delivery_address,
        'requester_name', coalesce(bp.commercial_name, p.full_name, ''),
        'requester_type', r.requester_type::text,
        'courier_name', cu.full_name,
        'created_at', r.created_at
      ) as item
    from public.service_requests r
    join public.delivery_services ds on ds.id = r.delivery_service_id
    left join public.profiles p on p.id = r.requester_id
    left join public.business_profiles bp on bp.user_id = r.requester_id
    left join lateral (
      select a.courier_id
      from public.service_request_assignments a
      where a.service_request_id = r.id
      order by a.active desc, a.assigned_at desc
      limit 1
    ) la on true
    left join public.profiles cu
      on cu.id = public.qg_courier_user(la.courier_id)
    where r.created_at >= p_start
      and r.created_at < p_end_exclusive
  ) x;

  return v_result;
end;
$$;

create or replace function public.requester_report_services(
  p_start timestamptz,
  p_end_exclusive timestamptz
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_result jsonb;
begin
  if v_uid is null or not exists (
    select 1
    from public.profiles p
    where p.id = v_uid
      and p.role::text in ('cliente', 'negocio')
      and p.active
  ) then
    raise exception 'Solo una cuenta activa de cliente o negocio puede consultar sus reportes.'
      using errcode = '42501';
  end if;

  if p_start is null
     or p_end_exclusive is null
     or p_end_exclusive <= p_start
     or p_end_exclusive - p_start > interval '10 years' then
    raise exception 'El periodo seleccionado no es válido.';
  end if;

  select coalesce(
    jsonb_agg(x.item order by x.created_at desc),
    '[]'::jsonb
  )
  into v_result
  from (
    select
      r.created_at,
      jsonb_build_object(
        'id', r.id,
        'requester_id', r.requester_id,
        'requester_type', r.requester_type::text,
        'delivery_service_id', r.delivery_service_id,
        'service_name', ds.name,
        'pickup_address', r.pickup_address,
        'pickup_contact_name', r.pickup_contact_name,
        'pickup_latitude', r.pickup_latitude,
        'pickup_longitude', r.pickup_longitude,
        'delivery_address', r.delivery_address,
        'delivery_contact_name', r.delivery_contact_name,
        'delivery_latitude', r.delivery_latitude,
        'delivery_longitude', r.delivery_longitude,
        'distance_km', r.distance_km,
        'duration_minutes', r.duration_minutes,
        'service_price', r.service_price,
        'notes', r.notes,
        'status', r.status::text,
        'payment_status', r.payment_status::text,
        'payment_method', r.payment_method,
        'payment_reference', r.payment_reference,
        'paid_at', r.paid_at,
        'created_at', r.created_at
      ) as item
    from public.service_requests r
    join public.delivery_services ds on ds.id = r.delivery_service_id
    where r.requester_id = v_uid
      and r.created_at >= p_start
      and r.created_at < p_end_exclusive
  ) x;

  return v_result;
end;
$$;

create or replace function public.courier_get_service_certificate_data()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_result jsonb;
begin
  if v_uid is null or not exists (
    select 1
    from public.profiles p
    where p.id = v_uid
      and p.role::text = 'repartidor'
      and p.active
  ) then
    raise exception 'Solo un repartidor activo puede solicitar esta constancia.'
      using errcode = '42501';
  end if;

  select jsonb_build_object(
    'courier_name', p.full_name,
    'document_type', p.document_type,
    'document_number', p.document_number,
    'completed_count', coalesce(history.completed_count, 0),
    'first_completed_at', history.first_completed_at,
    'last_completed_at', history.last_completed_at,
    'company', to_jsonb(settings)
  )
  into v_result
  from public.profiles p
  cross join public.central_company_settings settings
  left join lateral (
    select
      count(distinct r.id)::int as completed_count,
      min(coalesce(a.completed_at, r.created_at)) as first_completed_at,
      max(coalesce(a.completed_at, r.created_at)) as last_completed_at
    from public.service_request_assignments a
    join public.service_requests r on r.id = a.service_request_id
    where a.courier_id = public.qg_courier_key(
      'public.service_request_assignments'::regclass,
      v_uid
    )
      and r.status::text = 'completado'
  ) history on true
  where p.id = v_uid
    and settings.id;

  if v_result is null then
    raise exception 'No se encontró la información necesaria para la constancia.';
  end if;

  return v_result;
end;
$$;

revoke all on function public.central_get_company_settings()
  from public, anon;
revoke all on function public.central_set_company_settings(
  text, text, text, text, text, text, text, text
) from public, anon;
revoke all on function public.central_create_delivery_service(
  text, text, numeric, numeric, int, int, numeric, boolean
) from public, anon;
revoke all on function public.central_report_services(
  timestamptz, timestamptz
) from public, anon;
revoke all on function public.requester_report_services(
  timestamptz, timestamptz
) from public, anon;
revoke all on function public.courier_get_service_certificate_data()
  from public, anon;

grant execute on function public.central_get_company_settings()
  to authenticated;
grant execute on function public.central_set_company_settings(
  text, text, text, text, text, text, text, text
) to authenticated;
grant execute on function public.central_create_delivery_service(
  text, text, numeric, numeric, int, int, numeric, boolean
) to authenticated;
grant execute on function public.central_report_services(
  timestamptz, timestamptz
) to authenticated;
grant execute on function public.requester_report_services(
  timestamptz, timestamptz
) to authenticated;
grant execute on function public.courier_get_service_certificate_data()
  to authenticated;

commit;
