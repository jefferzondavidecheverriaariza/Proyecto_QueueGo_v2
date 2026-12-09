-- =====================================================================
-- QueueGo · BACKEND COMPLETO DESDE CERO (un solo archivo)
--
-- Para un proyecto de Supabase NUEVO / VACÍO.
--
-- PASOS:
--  1) Supabase > Authentication > Users > Add user > Create new user:
--     crea Central, Cliente y Negocio para pruebas.
--     Los repartidores se invitan desde Central después de desplegar la función.
--  2) Supabase > SQL Editor > New query > pega TODO este archivo > Run.
--  3) Ejecuta migrations/20261209_chat_messaging.sql para habilitar los chats
--     y avisos internos de mensajes.
--  4) Ejecuta migrations/20261209_central_company_settings_and_services.sql
--     para habilitar datos de la Central, nuevos servicios, reportes y constancias.
--
-- Crea: tablas, seguridad (RLS), servicios y tarifas iniciales, creación y
-- asignación automática de servicios, pase diario, notificaciones, Storage y
-- todas las funciones que usa la app. Corre en UNA transacción: si algo falla,
-- no queda nada a medias.
-- =====================================================================
begin;

-- #####################################################################
-- PARTE 0: BACKEND BASE (tablas, seguridad y lógica principal)
-- #####################################################################

-- ---------------------------------------------------------------------
-- 0.1 Tablas
-- ---------------------------------------------------------------------
create table if not exists public.profiles (
  id              uuid primary key references auth.users(id) on delete cascade,
  full_name       text not null default '',
  document_type   text,
  document_number text,
  phone           text,
  email           text not null default '',
  role            text not null default 'cliente'
                    check (role in ('cliente', 'negocio', 'repartidor', 'central')),
  avatar_url      text,
  active          boolean not null default true,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create table if not exists public.business_profiles (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null unique references public.profiles(id) on delete cascade,
  nit                 text,
  legal_name          text not null,
  commercial_name     text,
  address             text,
  description         text,
  logo_url            text,
  verification_status text not null default 'pendiente'
                        check (verification_status in ('pendiente', 'aprobado', 'rechazado')),
  created_at          timestamptz not null default now(),
  latitude            double precision,
  longitude           double precision
);

create table if not exists public.courier_profiles (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null unique references public.profiles(id) on delete cascade,
  vehicle_type        text,
  vehicle_plate       text,
  available           boolean not null default false,
  verification_status text not null default 'pendiente'
                        check (verification_status in ('pendiente', 'aprobado', 'rechazado')),
  created_at          timestamptz not null default now()
);

create table if not exists public.customer_addresses (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  label      text not null default 'Dirección',
  address    text not null,
  latitude   double precision not null,
  longitude  double precision not null,
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists idx_customer_addresses_user on public.customer_addresses (user_id);

create table if not exists public.delivery_services (
  id                     uuid primary key default gen_random_uuid(),
  name                   text not null,
  description            text,
  price_mode             text not null default 'fijo',
  base_price             numeric not null default 0 check (base_price >= 0),
  price_per_km           numeric not null default 0 check (price_per_km >= 0),
  included_minutes       int not null default 0 check (included_minutes >= 0),
  extra_interval_minutes int not null default 0 check (extra_interval_minutes >= 0),
  extra_interval_price   numeric not null default 0 check (extra_interval_price >= 0),
  is_active              boolean not null default true,
  created_at             timestamptz not null default now()
);

create table if not exists public.service_requests (
  id                  uuid primary key default gen_random_uuid(),
  requester_id        uuid not null references public.profiles(id) on delete cascade,
  requester_type      text not null check (requester_type in ('cliente', 'negocio')),
  delivery_service_id uuid not null references public.delivery_services(id),
  pickup_address      text not null,
  pickup_contact_name text,
  pickup_latitude     double precision not null,
  pickup_longitude    double precision not null,
  delivery_address    text not null,
  delivery_contact_name text,
  delivery_latitude   double precision not null,
  delivery_longitude  double precision not null,
  distance_km         numeric not null default 0,
  duration_minutes    int not null default 0,
  service_price       numeric not null default 0,
  notes               text,
  status              text not null default 'pendiente'
                        check (status in ('pendiente','pagado','asignado','aceptado','en_camino',
                                          'recogido','en_entrega','completado','cancelado')),
  payment_status      text not null default 'pendiente'
                        check (payment_status in ('pendiente','pagado','rechazado','cancelado')),
  payment_method      text check (payment_method is null or payment_method in ('efectivo', 'qr')),
  payment_reference   text,
  paid_at             timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);
alter table public.service_requests
  add column if not exists pickup_contact_name text,
  add column if not exists delivery_contact_name text;
create index if not exists idx_service_requests_requester
  on public.service_requests (requester_id, created_at desc);
create index if not exists idx_service_requests_status on public.service_requests (status);

create table if not exists public.service_request_assignments (
  id                 uuid primary key default gen_random_uuid(),
  service_request_id uuid not null references public.service_requests(id) on delete cascade,
  courier_id         uuid not null references public.profiles(id) on delete cascade,
  assigned_at        timestamptz not null default now(),
  accepted_at        timestamptz,
  completed_at       timestamptz,
  active             boolean not null default true
);
create index if not exists idx_assignments_courier_active
  on public.service_request_assignments (courier_id) where active;
create index if not exists idx_assignments_request
  on public.service_request_assignments (service_request_id);
-- Un servicio solo puede tener UNA asignación activa.
create unique index if not exists uq_assignment_one_active_per_request
  on public.service_request_assignments (service_request_id) where active;

create table if not exists public.service_request_ratings (
  id                 uuid primary key default gen_random_uuid(),
  service_request_id uuid not null unique references public.service_requests(id) on delete cascade,
  requester_id       uuid not null references public.profiles(id) on delete cascade,
  courier_id         uuid not null references public.profiles(id) on delete cascade,
  stars              int not null check (stars between 1 and 5),
  was_fast           boolean not null default false,
  was_careful        boolean not null default false,
  created_at         timestamptz not null default now()
);
create index if not exists idx_service_request_ratings_courier
  on public.service_request_ratings (courier_id);

create table if not exists public.courier_locations (
  courier_id uuid primary key references public.profiles(id) on delete cascade,
  latitude   double precision not null,
  longitude  double precision not null,
  heading    double precision,
  speed      double precision,
  updated_at timestamptz not null default now()
);

create table if not exists public.location_history (
  id          uuid primary key default gen_random_uuid(),
  courier_id  uuid not null references public.profiles(id) on delete cascade,
  latitude    double precision not null,
  longitude   double precision not null,
  recorded_at timestamptz not null default now()
);
create index if not exists idx_location_history_courier
  on public.location_history (courier_id, recorded_at desc);

create table if not exists public.payroll_settings (
  id           uuid primary key default gen_random_uuid(),
  daily_amount numeric not null default 15000 check (daily_amount > 0),
  is_active    boolean not null default true,
  created_at   timestamptz not null default now()
);

create table if not exists public.courier_daily_passes (
  id                uuid primary key default gen_random_uuid(),
  courier_id        uuid not null references public.profiles(id) on delete cascade,
  service_date      date not null,
  amount            numeric not null default 15000,
  status            text not null default 'pendiente'
                      check (status in ('pendiente', 'pagado', 'vencido')),
  payment_reference text,
  paid_at           timestamptz,
  created_at        timestamptz not null default now(),
  unique (courier_id, service_date)
);

-- ---------------------------------------------------------------------
-- 0.2 Datos iniciales: configuración y servicios
-- ---------------------------------------------------------------------
insert into public.payroll_settings (daily_amount, is_active)
select 15000, true
where not exists (select 1 from public.payroll_settings);

insert into public.delivery_services
  (name, description, price_mode, base_price, price_per_km, included_minutes,
   extra_interval_minutes, extra_interval_price)
select v.name, v.description, v.price_mode, v.base_price, 0, v.included_minutes,
       v.extra_interval_minutes, v.extra_interval_price
from (values
  ('Recoger y entregar', 'Recogemos un objeto y lo entregamos donde indiques.', 'fijo',   5000, 0,  0,    0),
  ('Pago de facturas',   'Pagamos tus facturas y te llevamos el comprobante.',   'fijo',   7000, 0,  0,    0),
  ('Consignaciones',     'Llevamos tu dinero al banco o punto de consignación.', 'tiempo', 10000, 60, 20, 1000),
  ('Compras',            'Compramos lo que necesites y te lo llevamos.',         'tiempo', 10000, 60, 20, 1000)
) as v(name, description, price_mode, base_price, included_minutes,
       extra_interval_minutes, extra_interval_price)
where not exists (select 1 from public.delivery_services);

-- ---------------------------------------------------------------------
-- 0.3 Funciones base
-- ---------------------------------------------------------------------
create or replace function public.is_central()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'central' and active
  );
$$;

create or replace function public.qg_set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at before update on public.profiles
  for each row execute function public.qg_set_updated_at();

drop trigger if exists trg_addresses_updated_at on public.customer_addresses;
create trigger trg_addresses_updated_at before update on public.customer_addresses
  for each row execute function public.qg_set_updated_at();

drop trigger if exists trg_requests_updated_at on public.service_requests;
create trigger trg_requests_updated_at before update on public.service_requests
  for each row execute function public.qg_set_updated_at();

-- Al crear un usuario en Auth se crea su perfil. Los repartidores solo pueden
-- llegar por invitación de Central; el rol "central" nunca se registra públicamente.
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

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Nadie puede cambiar su propio rol ni activar/desactivar su cuenta desde la app.
create or replace function public.protect_profile_security_fields()
returns trigger
language plpgsql
as $$
begin
  if (new.role is distinct from old.role or new.active is distinct from old.active
      or new.id is distinct from old.id or new.email is distinct from old.email)
     and current_user not in ('postgres', 'supabase_admin', 'service_role') then
    raise exception 'No puedes modificar campos protegidos de tu perfil.' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_profile_security_fields_trigger on public.profiles;
create trigger protect_profile_security_fields_trigger
  before update on public.profiles
  for each row execute function public.protect_profile_security_fields();

-- Cuando el solicitante registra su pago, el servicio pasa a "pagado".
create or replace function public.qg_payment_sets_status()
returns trigger
language plpgsql
as $$
begin
  if new.payment_status = 'pagado'
     and old.payment_status is distinct from 'pagado'
     and old.status = 'pendiente' then
    new.status := 'pagado';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_payment_sets_status on public.service_requests;
create trigger trg_payment_sets_status
  before update on public.service_requests
  for each row execute function public.qg_payment_sets_status();

-- ---------------------------------------------------------------------
-- 0.4 Crear servicio (el precio FINAL lo calcula el servidor)
-- ---------------------------------------------------------------------
create or replace function public.create_service_request(
  p_requester_type text,
  p_delivery_service_id uuid,
  p_pickup_address text,
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_delivery_address text,
  p_delivery_latitude double precision,
  p_delivery_longitude double precision,
  p_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid      uuid := auth.uid();
  v_profile  public.profiles;
  v_service  public.delivery_services;
  v_distance numeric;
  v_minutes  int;
  v_price    numeric;
  v_extra    int;
  v_row      public.service_requests;
  a double precision;
begin
  if v_uid is null then
    raise exception 'No autenticado.' using errcode = '28000';
  end if;

  select * into v_profile from public.profiles where id = v_uid;
  if not found or not v_profile.active then
    raise exception 'Tu cuenta no está activa.' using errcode = '42501';
  end if;

  if p_requester_type not in ('cliente', 'negocio') or v_profile.role <> p_requester_type then
    raise exception 'Tu cuenta no puede solicitar este tipo de servicio.' using errcode = '42501';
  end if;

  select * into v_service
  from public.delivery_services
  where id = p_delivery_service_id and is_active;
  if not found then
    raise exception 'El servicio seleccionado no está disponible.';
  end if;

  if char_length(btrim(coalesce(p_pickup_address, ''))) < 5
     or char_length(btrim(coalesce(p_delivery_address, ''))) < 5 then
    raise exception 'Escribe direcciones válidas.';
  end if;

  if p_pickup_latitude not between -90 and 90 or p_delivery_latitude not between -90 and 90
     or p_pickup_longitude not between -180 and 180 or p_delivery_longitude not between -180 and 180 then
    raise exception 'Ubicación no válida.';
  end if;

  -- Distancia en línea recta (Haversine), igual que la vista previa de la app.
  a := power(sin(radians(p_delivery_latitude - p_pickup_latitude) / 2), 2)
     + cos(radians(p_pickup_latitude)) * cos(radians(p_delivery_latitude))
       * power(sin(radians(p_delivery_longitude - p_pickup_longitude) / 2), 2);
  v_distance := round((6371 * 2 * asin(least(1, sqrt(a))))::numeric, 2);

  v_minutes := greatest(1, ceil(v_distance / 20.0 * 60)::int);

  v_price := v_service.base_price + (v_service.price_per_km * v_distance);

  if v_service.included_minutes > 0
     and v_service.extra_interval_minutes > 0
     and v_service.extra_interval_price > 0 then
    v_extra := ceil(greatest(0, v_minutes - v_service.included_minutes)::numeric
                    / v_service.extra_interval_minutes)::int;
    v_price := v_price + (v_extra * v_service.extra_interval_price);
  end if;

  insert into public.service_requests (
    requester_id, requester_type, delivery_service_id,
    pickup_address, pickup_latitude, pickup_longitude,
    delivery_address, delivery_latitude, delivery_longitude,
    distance_km, duration_minutes, service_price, notes
  ) values (
    v_uid, p_requester_type, p_delivery_service_id,
    btrim(p_pickup_address), p_pickup_latitude, p_pickup_longitude,
    btrim(p_delivery_address), p_delivery_latitude, p_delivery_longitude,
    v_distance, v_minutes, round(v_price), nullif(btrim(coalesce(p_notes, '')), '')
  )
  returning * into v_row;

  return to_jsonb(v_row);
end;
$$;

create or replace function public.create_service_request_with_contacts(
  p_requester_type text,
  p_delivery_service_id uuid,
  p_pickup_address text,
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_delivery_address text,
  p_delivery_latitude double precision,
  p_delivery_longitude double precision,
  p_pickup_contact_name text,
  p_delivery_contact_name text,
  p_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_service_name text;
  v_requires_recipient boolean;
  v_request jsonb;
  v_request_id uuid;
begin
  if char_length(btrim(coalesce(p_pickup_contact_name, ''))) < 2 then
    raise exception 'Ingresa el nombre de quien entrega.';
  end if;

  select name into v_service_name
  from public.delivery_services
  where id = p_delivery_service_id and is_active;
  if not found then
    raise exception 'El servicio seleccionado no está disponible.';
  end if;

  v_requires_recipient := lower(v_service_name) like '%recoger%';
  if v_requires_recipient
     and char_length(btrim(coalesce(p_delivery_contact_name, ''))) < 2 then
    raise exception 'Ingresa el nombre de quien recibe.';
  end if;

  v_request := public.create_service_request(
    p_requester_type,
    p_delivery_service_id,
    p_pickup_address,
    p_pickup_latitude,
    p_pickup_longitude,
    p_delivery_address,
    p_delivery_latitude,
    p_delivery_longitude,
    p_notes
  );
  v_request_id := (v_request ->> 'id')::uuid;

  update public.service_requests
  set pickup_contact_name = btrim(p_pickup_contact_name),
      delivery_contact_name = case
        when v_requires_recipient
          then nullif(btrim(coalesce(p_delivery_contact_name, '')), '')
        else null
      end
  where id = v_request_id and requester_id = auth.uid();

  if not found then
    raise exception 'No se pudieron guardar los contactos del servicio.';
  end if;

  select to_jsonb(r) into v_request
  from public.service_requests r
  where r.id = v_request_id;

  return v_request;
end;
$$;

-- ---------------------------------------------------------------------
-- 0.5 Asignación automática del repartidor
--     Criterios: repartidor activo y aprobado, disponible, GPS reciente
--     (15 min), pase de hoy pagado, máximo 2 servicios activos, menos
--     servicios activos primero y luego menor distancia a la recogida.
-- ---------------------------------------------------------------------
create or replace function public.qg_assign_request(p_request uuid)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req     public.service_requests;
  v_courier uuid;
begin
  perform pg_advisory_xact_lock(7771001);

  select * into v_req from public.service_requests where id = p_request for update;
  if not found or v_req.status not in ('pendiente', 'pagado') then
    return null;
  end if;

  if exists (
    select 1 from public.service_request_assignments
    where service_request_id = p_request and active
  ) then
    return null;
  end if;

  select cp.user_id
    into v_courier
  from public.courier_profiles cp
  join public.profiles p on p.id = cp.user_id
  join public.courier_locations l on l.courier_id = cp.user_id
  join public.courier_daily_passes d
    on d.courier_id = cp.user_id
   and d.service_date = public.qg_pass_date()
   and d.status = 'pagado'
  where p.role = 'repartidor'
    and p.active
    and cp.verification_status = 'aprobado'
    and cp.available
    and l.updated_at > now() - interval '15 minutes'
    and (select count(*) from public.service_request_assignments a
         where a.courier_id = cp.user_id and a.active) < 2
  order by
    (select count(*) from public.service_request_assignments a
      where a.courier_id = cp.user_id and a.active) asc,
    (6371 * 2 * asin(least(1, sqrt(
        power(sin(radians(l.latitude - v_req.pickup_latitude) / 2), 2)
        + cos(radians(v_req.pickup_latitude)) * cos(radians(l.latitude))
          * power(sin(radians(l.longitude - v_req.pickup_longitude) / 2), 2)
    )))) asc
  limit 1;

  if v_courier is null then
    return null;
  end if;

  insert into public.service_request_assignments (service_request_id, courier_id)
  values (p_request, v_courier);

  update public.service_requests set status = 'asignado' where id = p_request;

  return v_courier;
end;
$$;

-- Asigna los servicios que estaban esperando repartidor (se llama cuando un
-- repartidor disponible reporta su ubicación).
create or replace function public.qg_assign_pending_requests()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
begin
  for r in
    select id from public.service_requests
    where status in ('pendiente', 'pagado')
    order by created_at
    limit 10
  loop
    perform public.qg_assign_request(r.id);
  end loop;
end;
$$;

create or replace function public.auto_assign_service_request(p_service_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req     public.service_requests;
  v_courier uuid;
begin
  select * into v_req from public.service_requests where id = p_service_request_id;
  if not found then
    raise exception 'Servicio no encontrado.' using errcode = 'P0002';
  end if;

  if v_req.requester_id <> auth.uid() and not public.is_central() then
    raise exception 'No tienes acceso a este servicio.' using errcode = '42501';
  end if;

  if v_req.status not in ('pendiente', 'pagado') then
    raise exception 'El servicio aún no está listo para asignarse.';
  end if;

  v_courier := public.qg_assign_request(p_service_request_id);

  if v_courier is null then
    if exists (
      select 1 from public.service_request_assignments
      where service_request_id = p_service_request_id and active
    ) then
      return jsonb_build_object('assigned', true);
    end if;

    raise exception 'Por ahora no hay repartidores disponibles. Tu servicio quedó en espera.';
  end if;

  return jsonb_build_object('assigned', true);
end;
$$;

-- ---------------------------------------------------------------------
-- 0.6 Seguridad a nivel de fila (RLS) del backend base
-- ---------------------------------------------------------------------
alter table public.profiles                    enable row level security;
alter table public.business_profiles           enable row level security;
alter table public.courier_profiles            enable row level security;
alter table public.customer_addresses          enable row level security;
alter table public.delivery_services           enable row level security;
alter table public.service_requests            enable row level security;
alter table public.service_request_assignments enable row level security;
alter table public.service_request_ratings     enable row level security;
alter table public.courier_locations           enable row level security;
alter table public.location_history            enable row level security;
alter table public.payroll_settings            enable row level security;
alter table public.courier_daily_passes        enable row level security;

revoke all on public.profiles, public.business_profiles, public.courier_profiles,
              public.customer_addresses, public.delivery_services,
              public.service_requests, public.service_request_assignments,
              public.service_request_ratings,
              public.courier_locations, public.location_history,
              public.payroll_settings, public.courier_daily_passes
  from anon;

-- profiles: cada usuario ve y edita SOLO sus datos permitidos; Central ve todos.
revoke insert, update, delete on public.profiles from authenticated;
grant select on public.profiles to authenticated;
grant update (full_name, document_type, document_number, phone, avatar_url)
  on public.profiles to authenticated;

drop policy if exists profiles_select_own_or_central on public.profiles;
create policy profiles_select_own_or_central on public.profiles
  for select to authenticated using (id = auth.uid() or public.is_central());

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- business_profiles / courier_profiles: solo lectura propia (los cambios van por funciones).
revoke insert, update, delete on public.business_profiles, public.courier_profiles from authenticated;
grant select on public.business_profiles, public.courier_profiles to authenticated;

drop policy if exists business_profiles_select on public.business_profiles;
create policy business_profiles_select on public.business_profiles
  for select to authenticated using (user_id = auth.uid() or public.is_central());

drop policy if exists courier_profiles_select on public.courier_profiles;
create policy courier_profiles_select on public.courier_profiles
  for select to authenticated using (user_id = auth.uid() or public.is_central());

-- customer_addresses: CRUD propio.
grant select, insert, update, delete on public.customer_addresses to authenticated;

drop policy if exists addresses_select_own on public.customer_addresses;
create policy addresses_select_own on public.customer_addresses
  for select to authenticated using (user_id = auth.uid());
drop policy if exists addresses_insert_own on public.customer_addresses;
create policy addresses_insert_own on public.customer_addresses
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists addresses_update_own on public.customer_addresses;
create policy addresses_update_own on public.customer_addresses
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists addresses_delete_own on public.customer_addresses;
create policy addresses_delete_own on public.customer_addresses
  for delete to authenticated using (user_id = auth.uid());

-- delivery_services: todos los autenticados ven los activos (Central edita por función).
revoke insert, update, delete on public.delivery_services from authenticated;
grant select on public.delivery_services to authenticated;

drop policy if exists delivery_services_select_active on public.delivery_services;
create policy delivery_services_select_active on public.delivery_services
  for select to authenticated using (is_active or public.is_central());

-- service_requests: el solicitante ve los suyos; solo puede registrar su pago
-- mientras el servicio está pendiente. Elegir un método no marca el pago como pagado.
revoke insert, update, delete on public.service_requests from authenticated;
grant select on public.service_requests to authenticated;
revoke update (payment_status, paid_at) on public.service_requests from authenticated;
grant update (payment_method, payment_reference)
  on public.service_requests to authenticated;

drop policy if exists service_requests_select on public.service_requests;
create policy service_requests_select on public.service_requests
  for select to authenticated using (requester_id = auth.uid() or public.is_central());

drop policy if exists service_requests_update_payment on public.service_requests;
create policy service_requests_update_payment on public.service_requests
  for update to authenticated
  using (requester_id = auth.uid() and status = 'pendiente')
  with check (requester_id = auth.uid());

-- Asignaciones: lectura para solicitante, repartidor asignado y Central.
revoke insert, update, delete on public.service_request_assignments from authenticated;
grant select on public.service_request_assignments to authenticated;

drop policy if exists assignments_select on public.service_request_assignments;
create policy assignments_select on public.service_request_assignments
  for select to authenticated
  using (
    courier_id = auth.uid()
    or public.is_central()
    or exists (
      select 1 from public.service_requests r
      where r.id = service_request_id and r.requester_id = auth.uid()
    )
  );

revoke all on public.service_request_ratings from public, anon, authenticated;

-- Ubicaciones, historial, pases y configuración: solo Central lee directo
-- (el resto se consulta mediante funciones controladas).
revoke insert, update, delete on public.courier_locations, public.location_history,
                                  public.payroll_settings, public.courier_daily_passes
  from authenticated;
grant select on public.courier_locations, public.location_history,
                public.payroll_settings, public.courier_daily_passes to authenticated;

drop policy if exists courier_locations_select on public.courier_locations;
create policy courier_locations_select on public.courier_locations
  for select to authenticated using (courier_id = auth.uid() or public.is_central());

drop policy if exists location_history_select on public.location_history;
create policy location_history_select on public.location_history
  for select to authenticated using (courier_id = auth.uid() or public.is_central());

drop policy if exists payroll_settings_select on public.payroll_settings;
create policy payroll_settings_select on public.payroll_settings
  for select to authenticated using (public.is_central());

drop policy if exists courier_daily_passes_select on public.courier_daily_passes;
create policy courier_daily_passes_select on public.courier_daily_passes
  for select to authenticated using (courier_id = auth.uid() or public.is_central());

-- Permisos de ejecución de las funciones base.
revoke all on function public.create_service_request(text, uuid, text, double precision,
  double precision, text, double precision, double precision, text) from public, anon;
grant execute on function public.create_service_request(text, uuid, text, double precision,
  double precision, text, double precision, double precision, text) to authenticated;

revoke all on function public.create_service_request_with_contacts(
  text, uuid, text, double precision, double precision, text,
  double precision, double precision, text, text, text
) from public, anon;
grant execute on function public.create_service_request_with_contacts(
  text, uuid, text, double precision, double precision, text,
  double precision, double precision, text, text, text
) to authenticated;

revoke all on function public.auto_assign_service_request(uuid) from public, anon;
grant execute on function public.auto_assign_service_request(uuid) to authenticated;

revoke all on function public.qg_assign_request(uuid) from public, anon, authenticated;
revoke all on function public.qg_assign_pending_requests() from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;

revoke all on function public.is_central() from public, anon;
grant execute on function public.is_central() to authenticated;

-- #####################################################################
-- PARTE 1: perfil, métodos de pago, notificaciones y Storage
-- #####################################################################

-- ---------------------------------------------------------------------
-- 1. Métodos de pago del usuario (CRUD de "Métodos de pago")
-- ---------------------------------------------------------------------
create table if not exists public.payment_methods (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  kind       text not null check (kind in ('efectivo', 'qr')),
  label      text not null check (char_length(btrim(label)) between 1 and 60),
  provider   text check (provider is null
                         or provider in ('Nequi', 'Daviplata', 'Bancolombia', 'Otro')),
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_payment_methods_user
  on public.payment_methods (user_id);

-- Un solo método principal por usuario.
create unique index if not exists uq_payment_methods_one_default
  on public.payment_methods (user_id) where is_default;

alter table public.payment_methods enable row level security;

revoke all on public.payment_methods from anon;
grant select, insert, update, delete on public.payment_methods to authenticated;

drop policy if exists payment_methods_select_own on public.payment_methods;
create policy payment_methods_select_own on public.payment_methods
  for select to authenticated using (user_id = auth.uid());

drop policy if exists payment_methods_insert_own on public.payment_methods;
create policy payment_methods_insert_own on public.payment_methods
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists payment_methods_update_own on public.payment_methods;
create policy payment_methods_update_own on public.payment_methods
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists payment_methods_delete_own on public.payment_methods;
create policy payment_methods_delete_own on public.payment_methods
  for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------
-- 2. Notificaciones (campana del encabezado)
-- ---------------------------------------------------------------------
create table if not exists public.notifications (
  id                 uuid primary key default gen_random_uuid(),
  user_id            uuid not null references public.profiles(id) on delete cascade,
  title              text not null,
  body               text not null,
  type               text,
  service_request_id uuid references public.service_requests(id) on delete cascade,
  is_read            boolean not null default false,
  created_at         timestamptz not null default now()
);

create index if not exists idx_notifications_user_created
  on public.notifications (user_id, created_at desc);

alter table public.notifications enable row level security;

revoke all on public.notifications from anon;
revoke all on public.notifications from authenticated;
grant select on public.notifications to authenticated;
-- El usuario solo puede marcar como leída (no editar el contenido).
grant update (is_read) on public.notifications to authenticated;

drop policy if exists notifications_select_own on public.notifications;
create policy notifications_select_own on public.notifications
  for select to authenticated using (user_id = auth.uid());

drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Las notificaciones las crea el backend (trigger), nunca el cliente.

-- ---------------------------------------------------------------------
-- 3. Trigger: notificar al solicitante cuando cambia su servicio
--    (Observer a nivel de base de datos). Nunca bloquea la operación.
-- ---------------------------------------------------------------------
create or replace function public.notify_service_request_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_title text;
  v_body  text;
  v_type  text;
begin
  begin
    if tg_op = 'INSERT' then
      insert into public.notifications (user_id, title, body, type, service_request_id)
      values (new.requester_id, 'Servicio solicitado',
              'Registramos tu solicitud.', 'pendiente', new.id);
      return new;
    end if;

    if new.status::text is distinct from old.status::text then
      v_type := new.status::text;

      case v_type
        when 'pagado'     then v_title := 'Pago registrado';
                               v_body  := 'Estamos buscando un repartidor para tu servicio.';
        when 'asignado'   then v_title := 'Repartidor asignado';
                               v_body  := 'Ya tenemos un repartidor para tu servicio.';
        when 'recogido'   then v_title := 'Pedido recogido';
                               v_body  := 'El pedido fue recogido y va hacia ti.';
        when 'en_camino'  then v_title := 'Repartidor en camino';
                               v_body  := 'El repartidor va en camino a recoger el pedido.';
        when 'en_entrega' then v_title := 'En camino a la entrega';
                               v_body  := 'El pedido fue recogido y el repartidor va hacia ti.';
        when 'entregado'  then v_title := 'Entrega completada';
                               v_body  := 'Tu servicio fue entregado.';
        when 'completado' then v_title := 'Servicio completado';
                               v_body  := 'Gracias por usar QueueGo.';
        when 'cancelado'  then v_title := 'Servicio cancelado';
                               v_body  := 'Tu servicio fue cancelado.';
        else v_title := null;
      end case;

      if v_title is not null then
        insert into public.notifications (user_id, title, body, type, service_request_id)
        values (new.requester_id, v_title, v_body, v_type, new.id);
      end if;

    elsif new.payment_status::text is distinct from old.payment_status::text
          and new.payment_status::text = 'pagado' then
      insert into public.notifications (user_id, title, body, type, service_request_id)
      values (new.requester_id, 'Pago registrado',
              'El repartidor confirmó que recibió el pago.', 'pagado', new.id);
    end if;
  exception when others then
    -- Una falla al notificar nunca debe impedir el cambio del servicio.
    null;
  end;

  return new;
end;
$$;

revoke all on function public.notify_service_request_change() from public;

drop trigger if exists trg_notify_service_request_change on public.service_requests;
create trigger trg_notify_service_request_change
  after insert or update on public.service_requests
  for each row execute function public.notify_service_request_change();

-- ---------------------------------------------------------------------
-- 4. Storage: buckets y políticas (cada usuario solo en su carpeta)
--    avatars y business-logos: públicos (se muestran sin sesión).
--    courier-qr y delivery-evidence: PRIVADOS (URL firmada).
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('avatars',           'avatars',           true,  2097152, array['image/jpeg', 'image/png']),
  ('business-logos',    'business-logos',    true,  2097152, array['image/jpeg', 'image/png']),
  ('courier-qr',        'courier-qr',        false, 2097152, array['image/jpeg', 'image/png']),
  ('delivery-evidence', 'delivery-evidence', false, 5242880, array['image/jpeg', 'image/png'])
on conflict (id) do nothing;

do $$
declare
  b text;
begin
  foreach b in array array['avatars', 'business-logos', 'courier-qr', 'delivery-evidence']
  loop
    execute format('drop policy if exists %I on storage.objects', b || '_own_select');
    execute format(
      'create policy %I on storage.objects for select to authenticated
         using (bucket_id = %L and (storage.foldername(name))[1] = auth.uid()::text)',
      b || '_own_select', b);

    execute format('drop policy if exists %I on storage.objects', b || '_own_insert');
    execute format(
      'create policy %I on storage.objects for insert to authenticated
         with check (bucket_id = %L and (storage.foldername(name))[1] = auth.uid()::text)',
      b || '_own_insert', b);

    execute format('drop policy if exists %I on storage.objects', b || '_own_update');
    execute format(
      'create policy %I on storage.objects for update to authenticated
         using (bucket_id = %L and (storage.foldername(name))[1] = auth.uid()::text)
         with check (bucket_id = %L and (storage.foldername(name))[1] = auth.uid()::text)',
      b || '_own_update', b, b);

    execute format('drop policy if exists %I on storage.objects', b || '_own_delete');
    execute format(
      'create policy %I on storage.objects for delete to authenticated
         using (bucket_id = %L and (storage.foldername(name))[1] = auth.uid()::text)',
      b || '_own_delete', b);
  end loop;
end
$$;

-- ---------------------------------------------------------------------
-- 5. Columnas de apoyo (se usarán en la siguiente entrega)
-- ---------------------------------------------------------------------
alter table public.profiles
  add column if not exists avatar_url text;

alter table public.courier_profiles
  add column if not exists qr_image_path text,
  add column if not exists qr_provider   text,
  add column if not exists qr_reference  text;

-- #####################################################################
-- PARTE 2: negocio, repartidor, central y seguridad
-- #####################################################################

-- ---------------------------------------------------------------------
-- 0. COMPROBACIONES PREVIAS (si falla, el mensaje dice qué falta)
-- ---------------------------------------------------------------------
do $$
declare
  t text;
begin
  foreach t in array array[
    'profiles', 'courier_profiles', 'business_profiles', 'service_requests',
    'service_request_assignments', 'courier_daily_passes', 'payroll_settings',
    'courier_locations', 'location_history', 'delivery_services',
    'notifications', 'payment_methods'
  ] loop
    if to_regclass('public.' || t) is null then
      raise exception 'Falta la tabla public.%. Ejecuta primero 001_entrega1_cliente.sql y revisa tu backend.', t;
    end if;
  end loop;

  if to_regprocedure('public.is_central()') is null then
    raise exception 'Falta la función public.is_central() de tu backend.';
  end if;

  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'courier_profiles'
      and column_name = 'qr_image_path'
  ) then
    raise exception 'Faltan las columnas de QR en courier_profiles. Ejecuta primero 001_entrega1_cliente.sql.';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgrelid = 'public.profiles'::regclass
      and tgname = 'protect_profile_security_fields_trigger'
  ) then
    raise notice 'AVISO: no existe el trigger protect_profile_security_fields_trigger; activar/desactivar cuentas funcionará sin desactivarlo.';
  end if;
end
$$;

-- ---------------------------------------------------------------------
-- 1. FUNCIONES AUXILIARES (no se exponen a la app)
-- ---------------------------------------------------------------------

-- Tabla a la que apunta la FK courier_id (profiles o courier_profiles).
create or replace function public.qg_courier_fk_target(p_table regclass)
returns text
language sql
stable
security definer
set search_path = public, pg_catalog
as $$
  select c.confrelid::regclass::text
  from pg_constraint c
  join pg_attribute a
    on a.attrelid = c.conrelid and a.attname = 'courier_id' and a.attnum = any (c.conkey)
  where c.conrelid = p_table and c.contype = 'f'
  limit 1;
$$;

-- Valor que debe guardarse en <tabla>.courier_id para un usuario repartidor.
create or replace function public.qg_courier_key(p_table regclass, p_user uuid default auth.uid())
returns uuid
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_target text;
  v_id uuid;
begin
  v_target := public.qg_courier_fk_target(p_table);

  if v_target like '%courier_profiles' then
    select id into v_id from public.courier_profiles where user_id = p_user;
    return v_id;
  end if;

  return p_user;
end;
$$;

-- Usuario (profiles.id) dueño de un courier_id de cualquier tabla.
create or replace function public.qg_courier_user(p_courier uuid)
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select cp.user_id from public.courier_profiles cp where cp.id = p_courier),
    p_courier
  );
$$;

create or replace function public.qg_is_courier_id(p_courier uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select p_courier is not null and public.qg_courier_user(p_courier) = auth.uid();
$$;

create or replace function public.qg_require_central()
returns void
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_central() then
    raise exception 'Operación no permitida.' using errcode = '42501';
  end if;
end;
$$;

-- Fecha del pase: cada pase rige desde las 8:00 a. m. hasta las 8:00 a. m. siguiente.
create or replace function public.qg_pass_date()
returns date
language sql
stable
as $$
  select ((now() at time zone 'America/Bogota') - interval '8 hours')::date;
$$;

create or replace function public.qg_daily_pass_amount()
returns numeric
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select daily_amount from public.payroll_settings where is_active limit 1),
    15000
  );
$$;

-- Obtiene (o crea) el pase de hoy del repartidor.
create or replace function public.qg_today_pass(p_user uuid)
returns public.courier_daily_passes
language plpgsql
security definer
set search_path = public
as $$
declare
  v_key uuid := public.qg_courier_key('public.courier_daily_passes'::regclass, p_user);
  v_pass public.courier_daily_passes;
begin
  if v_key is null then
    return null;
  end if;

  select * into v_pass
  from public.courier_daily_passes
  where courier_id = v_key and service_date = public.qg_pass_date()
  limit 1;

  if found then
    return v_pass;
  end if;

  insert into public.courier_daily_passes (courier_id, service_date, amount)
  values (v_key, public.qg_pass_date(), public.qg_daily_pass_amount())
  returning * into v_pass;

  return v_pass;
end;
$$;

create or replace function public.qg_courier_assigned_to(p_request uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.service_request_assignments a
    where a.service_request_id = p_request and public.qg_is_courier_id(a.courier_id)
  );
$$;

-- ---------------------------------------------------------------------
-- 2. TABLAS NUEVAS
-- ---------------------------------------------------------------------

-- Código de entrega (solo se lee mediante funciones; nadie lo consulta directo).
create table if not exists public.service_delivery_codes (
  service_request_id uuid primary key references public.service_requests(id) on delete cascade,
  code               text not null,
  attempts           int  not null default 0,
  created_at         timestamptz not null default now()
);
alter table public.service_delivery_codes enable row level security;
revoke all on public.service_delivery_codes from anon, authenticated;

-- Evidencia de entrega.
create table if not exists public.service_delivery_confirmations (
  id                 uuid primary key default gen_random_uuid(),
  service_request_id uuid not null unique references public.service_requests(id) on delete cascade,
  courier_id         uuid not null,
  confirmation_code  text not null,
  photo_path         text not null,
  confirmed_at       timestamptz not null default now()
);
alter table public.service_delivery_confirmations enable row level security;
revoke all on public.service_delivery_confirmations from anon;
grant select on public.service_delivery_confirmations to authenticated;

drop policy if exists sdc_select_participants on public.service_delivery_confirmations;
create policy sdc_select_participants on public.service_delivery_confirmations
  for select to authenticated
  using (
    public.is_central()
    or public.qg_courier_assigned_to(service_request_id)
    or exists (
      select 1 from public.service_requests r
      where r.id = service_request_id and r.requester_id = auth.uid()
    )
  );

-- Historial de estados del servicio.
create table if not exists public.service_request_status_history (
  id                 uuid primary key default gen_random_uuid(),
  service_request_id uuid not null references public.service_requests(id) on delete cascade,
  status             text not null,
  changed_by         uuid,
  created_at         timestamptz not null default now()
);
create index if not exists idx_srsh_request
  on public.service_request_status_history (service_request_id, created_at);
alter table public.service_request_status_history enable row level security;
revoke all on public.service_request_status_history from anon;
grant select on public.service_request_status_history to authenticated;

drop policy if exists srsh_select_participants on public.service_request_status_history;
create policy srsh_select_participants on public.service_request_status_history
  for select to authenticated
  using (
    public.is_central()
    or public.qg_courier_assigned_to(service_request_id)
    or exists (
      select 1 from public.service_requests r
      where r.id = service_request_id and r.requester_id = auth.uid()
    )
  );

-- Incidencias.
create table if not exists public.incidents (
  id                 uuid primary key default gen_random_uuid(),
  service_request_id uuid references public.service_requests(id) on delete set null,
  reported_by        uuid not null references public.profiles(id) on delete cascade,
  description        text not null check (char_length(btrim(description)) between 5 and 400),
  status             text not null default 'abierta' check (status in ('abierta', 'resuelta')),
  created_at         timestamptz not null default now(),
  resolved_at        timestamptz
);
create index if not exists idx_incidents_status on public.incidents (status, created_at desc);
alter table public.incidents enable row level security;
revoke all on public.incidents from anon;
grant select on public.incidents to authenticated;

drop policy if exists incidents_select_own_or_central on public.incidents;
create policy incidents_select_own_or_central on public.incidents
  for select to authenticated
  using (reported_by = auth.uid() or public.is_central());

-- ---------------------------------------------------------------------
-- 3. TRIGGERS
-- ---------------------------------------------------------------------

-- 3.1 Código de entrega al crear el servicio.
create or replace function public.qg_create_delivery_code()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.service_delivery_codes (service_request_id, code)
  values (new.id, (floor(random() * 900000) + 100000)::int::text)
  on conflict (service_request_id) do nothing;
  return new;
end;
$$;

drop trigger if exists trg_qg_create_delivery_code on public.service_requests;
create trigger trg_qg_create_delivery_code
  after insert on public.service_requests
  for each row execute function public.qg_create_delivery_code();

-- Códigos para los servicios que ya existían.
insert into public.service_delivery_codes (service_request_id, code)
select r.id, (floor(random() * 900000) + 100000)::int::text
from public.service_requests r
on conflict (service_request_id) do nothing;

-- 3.2 Historial de estados.
create or replace function public.qg_log_status_history()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  begin
    if tg_op = 'INSERT' or new.status::text is distinct from old.status::text then
      insert into public.service_request_status_history (service_request_id, status, changed_by)
      values (new.id, new.status::text, auth.uid());
    end if;
  exception when others then
    null; -- nunca bloquea la operación
  end;
  return new;
end;
$$;

drop trigger if exists trg_qg_log_status_history on public.service_requests;
create trigger trg_qg_log_status_history
  after insert or update on public.service_requests
  for each row execute function public.qg_log_status_history();

-- 3.3 Un negocio no aprobado no puede solicitar servicios (validación en el backend).
create or replace function public.qg_guard_service_request_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.requester_type::text = 'negocio' then
    if not exists (
      select 1 from public.business_profiles b
      where b.user_id = new.requester_id and b.verification_status::text = 'aprobado'
    ) then
      raise exception 'Tu negocio aún no está aprobado por Central.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_qg_guard_service_request_insert on public.service_requests;
create trigger trg_qg_guard_service_request_insert
  before insert on public.service_requests
  for each row execute function public.qg_guard_service_request_insert();

-- 3.4 Avisar al repartidor cuando se le asigna un servicio.
create or replace function public.qg_notify_assignment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  begin
    insert into public.notifications (user_id, title, body, type, service_request_id)
    values (
      public.qg_courier_user(new.courier_id),
      'Nuevo servicio asignado',
      'Tienes un servicio nuevo. Revísalo y acéptalo.',
      'asignado',
      new.service_request_id
    );
  exception when others then
    null;
  end;
  return new;
end;
$$;

drop trigger if exists trg_qg_notify_assignment on public.service_request_assignments;
create trigger trg_qg_notify_assignment
  after insert on public.service_request_assignments
  for each row execute function public.qg_notify_assignment();

-- ---------------------------------------------------------------------
-- 4. REGISTRO Y APROBACIÓN (negocio / repartidor)
-- ---------------------------------------------------------------------

-- Crea el perfil de rol (pendiente) con los datos del registro y devuelve su estado.
create or replace function public.ensure_role_profile()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid    uuid := auth.uid();
  v_role   text;
  v_meta   jsonb := coalesce(auth.jwt() -> 'user_metadata', '{}'::jsonb);
  v_status text;
begin
  if v_uid is null then
    raise exception 'No autenticado.' using errcode = '28000';
  end if;

  select role::text into v_role from public.profiles where id = v_uid;

  if v_role = 'negocio' then
    select verification_status::text into v_status
    from public.business_profiles where user_id = v_uid;

    if not found then
      insert into public.business_profiles
        (user_id, legal_name, commercial_name, nit, address, verification_status)
      values (
        v_uid,
        coalesce(nullif(btrim(v_meta ->> 'business_legal_name'), ''),
                 nullif(btrim(v_meta ->> 'business_commercial_name'), ''), 'Negocio'),
        nullif(btrim(v_meta ->> 'business_commercial_name'), ''),
        nullif(btrim(v_meta ->> 'business_nit'), ''),
        nullif(btrim(v_meta ->> 'business_address'), ''),
        'pendiente'
      )
      returning verification_status::text into v_status;
    end if;

    return jsonb_build_object('verification_status', v_status);

  elsif v_role = 'repartidor' then
    select verification_status::text into v_status
    from public.courier_profiles where user_id = v_uid;

    if not found then
      insert into public.courier_profiles
        (user_id, vehicle_type, vehicle_plate, available, verification_status)
      values (
        v_uid,
        nullif(btrim(v_meta ->> 'vehicle_type'), ''),
        nullif(upper(btrim(v_meta ->> 'vehicle_plate')), ''),
        false,
        'pendiente'
      )
      returning verification_status::text into v_status;
    end if;

    return jsonb_build_object('verification_status', v_status);
  end if;

  return jsonb_build_object('verification_status', 'aprobado');
end;
$$;

-- ---------------------------------------------------------------------
-- 5. NEGOCIO
-- ---------------------------------------------------------------------
create or replace function public.business_get_my()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_row public.business_profiles;
begin
  select * into v_row from public.business_profiles where user_id = auth.uid();
  if not found then
    return '{}'::jsonb;
  end if;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.business_update_info(
  p_legal_name text,
  p_commercial_name text,
  p_nit text,
  p_address text,
  p_description text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if char_length(btrim(coalesce(p_commercial_name, ''))) < 2 then
    raise exception 'El nombre del negocio es obligatorio.';
  end if;

  update public.business_profiles
     set legal_name      = coalesce(nullif(btrim(p_legal_name), ''), btrim(p_commercial_name)),
         commercial_name = btrim(p_commercial_name),
         nit             = nullif(btrim(p_nit), ''),
         address         = nullif(btrim(p_address), ''),
         description     = nullif(btrim(p_description), '')
   where user_id = auth.uid();

  if not found then
    raise exception 'No tienes un negocio registrado.' using errcode = '42501';
  end if;
end;
$$;

create or replace function public.business_set_logo(p_logo_url text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.business_profiles set logo_url = p_logo_url where user_id = auth.uid();
  if not found then
    raise exception 'No tienes un negocio registrado.' using errcode = '42501';
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- 6. SOLICITANTE (cliente / negocio): seguimiento, cancelación, incidencias
-- ---------------------------------------------------------------------
create or replace function public.service_tracking_info(p_request_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_req     public.service_requests;
  v_assign  public.service_request_assignments;
  v_user    uuid;
  v_cp      public.courier_profiles;
  v_prof    public.profiles;
  v_loc     public.courier_locations;
  v_loc_key uuid;
  v_code    text;
  v_result  jsonb := '{}'::jsonb;
begin
  select * into v_req from public.service_requests where id = p_request_id;
  if not found then
    raise exception 'Servicio no encontrado.' using errcode = 'P0002';
  end if;

  if v_req.requester_id <> auth.uid() and not public.is_central() then
    raise exception 'No tienes acceso a este servicio.' using errcode = '42501';
  end if;

  select code into v_code from public.service_delivery_codes where service_request_id = p_request_id;
  v_result := jsonb_build_object('delivery_code', v_code);

  select * into v_assign
  from public.service_request_assignments
  where service_request_id = p_request_id
  order by active desc, assigned_at desc
  limit 1;

  if found and v_req.status::text <> 'cancelado' then
    v_user := public.qg_courier_user(v_assign.courier_id);

    select * into v_cp from public.courier_profiles where user_id = v_user;
    select * into v_prof from public.profiles where id = v_user;

    v_loc_key := public.qg_courier_key('public.courier_locations'::regclass, v_user);
    select * into v_loc from public.courier_locations where courier_id = v_loc_key;

    v_result := v_result || jsonb_build_object(
      'courier_name', v_prof.full_name,
      'courier_phone', v_prof.phone,
      'vehicle_type', v_cp.vehicle_type,
      'vehicle_plate', v_cp.vehicle_plate,
      'qr_image_path', v_cp.qr_image_path,
      'qr_provider', v_cp.qr_provider,
      'qr_reference', v_cp.qr_reference,
      'courier_latitude', v_loc.latitude,
      'courier_longitude', v_loc.longitude,
      'location_updated_at', v_loc.updated_at,
      'courier_rating', (
        select round(avg(stars)::numeric, 1)
        from public.service_request_ratings
        where courier_id = v_user
      ),
      'courier_rating_count', (
        select count(*)
        from public.service_request_ratings
        where courier_id = v_user
      ),
      'rating_submitted', exists (
        select 1
        from public.service_request_ratings
        where service_request_id = p_request_id
          and requester_id = auth.uid()
      )
    );
  end if;

  return v_result;
end;
$$;

create or replace function public.requester_rate_courier(
  p_request_id uuid,
  p_stars int,
  p_was_fast boolean,
  p_was_careful boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req public.service_requests;
  v_courier uuid;
begin
  if auth.uid() is null then
    raise exception 'No autenticado.' using errcode = '28000';
  end if;

  if p_stars is null or p_stars not between 1 and 5 then
    raise exception 'Selecciona una calificación de 1 a 5 estrellas.';
  end if;

  select * into v_req
  from public.service_requests
  where id = p_request_id
  for update;

  if not found or v_req.requester_id <> auth.uid() then
    raise exception 'No tienes acceso a este servicio.' using errcode = '42501';
  end if;

  if v_req.status::text <> 'completado' or v_req.payment_status::text <> 'pagado' then
    raise exception 'La calificación estará disponible cuando la entrega y el pago estén confirmados.';
  end if;

  select public.qg_courier_user(a.courier_id)
    into v_courier
  from public.service_request_assignments a
  where a.service_request_id = p_request_id
  order by a.completed_at desc nulls last, a.assigned_at desc
  limit 1;

  if v_courier is null then
    raise exception 'No encontramos el repartidor de este servicio.';
  end if;

  insert into public.service_request_ratings
    (service_request_id, requester_id, courier_id, stars, was_fast, was_careful)
  values (
    p_request_id, auth.uid(), v_courier, p_stars,
    coalesce(p_was_fast, false), coalesce(p_was_careful, false)
  );
exception
  when unique_violation then
    raise exception 'Ya calificaste este servicio.';
end;
$$;

create or replace function public.requester_cancel_service(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req public.service_requests;
begin
  select * into v_req from public.service_requests where id = p_request_id for update;

  if not found or v_req.requester_id <> auth.uid() then
    raise exception 'No tienes acceso a este servicio.' using errcode = '42501';
  end if;

  if v_req.status::text not in ('pendiente', 'pagado', 'asignado') then
    raise exception 'Este servicio ya no se puede cancelar.';
  end if;

  update public.service_requests set status = 'cancelado' where id = p_request_id;

  update public.service_request_assignments
     set active = false
   where service_request_id = p_request_id and active;
end;
$$;

create or replace function public.report_incident(p_request_id uuid, p_description text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req public.service_requests;
begin
  if auth.uid() is null then
    raise exception 'No autenticado.' using errcode = '28000';
  end if;

  select * into v_req from public.service_requests where id = p_request_id;
  if not found then
    raise exception 'Servicio no encontrado.' using errcode = 'P0002';
  end if;

  if v_req.requester_id <> auth.uid()
     and not public.qg_courier_assigned_to(p_request_id)
     and not public.is_central() then
    raise exception 'No tienes acceso a este servicio.' using errcode = '42501';
  end if;

  insert into public.incidents (service_request_id, reported_by, description)
  values (p_request_id, auth.uid(), btrim(p_description));
end;
$$;

-- ---------------------------------------------------------------------
-- 7. REPARTIDOR
-- ---------------------------------------------------------------------
create or replace function public.courier_get_dashboard()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid    uuid := auth.uid();
  v_cp     public.courier_profiles;
  v_pass   public.courier_daily_passes;
  v_akey   uuid;
  v_day0   timestamptz := (date_trunc('day', now() at time zone 'America/Bogota') at time zone 'America/Bogota');
  v_active int;
  v_done   int;
  v_earn   numeric;
begin
  select * into v_cp from public.courier_profiles where user_id = v_uid;
  if not found then
    raise exception 'No tienes un perfil de repartidor.' using errcode = '42501';
  end if;

  v_pass := public.qg_today_pass(v_uid);
  v_akey := public.qg_courier_key('public.service_request_assignments'::regclass, v_uid);

  select count(*) into v_active
  from public.service_request_assignments
  where courier_id = v_akey and active;

  select count(*), coalesce(sum(r.service_price), 0) into v_done, v_earn
  from public.service_request_assignments a
  join public.service_requests r on r.id = a.service_request_id
  where a.courier_id = v_akey
    and r.status::text = 'completado'
    and a.completed_at >= v_day0;

  return jsonb_build_object(
    'available', v_cp.available,
    'verification_status', v_cp.verification_status::text,
    'vehicle_type', v_cp.vehicle_type,
    'vehicle_plate', v_cp.vehicle_plate,
    'pass_id', v_pass.id,
    'pass_paid', coalesce(v_pass.status::text = 'pagado', false),
    'pass_amount', coalesce(v_pass.amount, public.qg_daily_pass_amount()),
    'pass_reference', v_pass.payment_reference,
    'active_services', v_active,
    'completed_today', v_done,
    'earnings_today', v_earn,
    'qr_image_path', v_cp.qr_image_path,
    'qr_provider', v_cp.qr_provider,
    'qr_reference', v_cp.qr_reference
  );
end;
$$;

create or replace function public.courier_my_rating()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null or not exists (
    select 1 from public.courier_profiles where user_id = v_uid
  ) then
    raise exception 'No tienes un perfil de repartidor.' using errcode = '42501';
  end if;

  return jsonb_build_object(
    'rating', (
      select round(avg(stars)::numeric, 1)
      from public.service_request_ratings
      where courier_id = v_uid
    ),
    'rating_count', (
      select count(*)
      from public.service_request_ratings
      where courier_id = v_uid
    )
  );
end;
$$;

create or replace function public.courier_set_availability(p_available boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_cp   public.courier_profiles;
  v_pass public.courier_daily_passes;
begin
  select * into v_cp from public.courier_profiles where user_id = v_uid for update;
  if not found then
    raise exception 'No tienes un perfil de repartidor.' using errcode = '42501';
  end if;

  if p_available then
    if v_cp.verification_status::text <> 'aprobado' then
      raise exception 'Tu cuenta aún no está aprobada por Central.';
    end if;

    v_pass := public.qg_today_pass(v_uid);
    if v_pass.status::text is distinct from 'pagado' then
      raise exception 'Necesitas el pase diario pagado para activarte.';
    end if;
  end if;

  update public.courier_profiles set available = p_available where id = v_cp.id;

  if p_available then
    begin
      perform public.qg_assign_pending_requests();
    exception when others then
      null;
    end;
  end if;
end;
$$;

create or replace function public.courier_report_pass_payment(p_reference text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_pass public.courier_daily_passes;
begin
  if not exists (select 1 from public.courier_profiles where user_id = v_uid) then
    raise exception 'No tienes un perfil de repartidor.' using errcode = '42501';
  end if;

  if char_length(btrim(coalesce(p_reference, ''))) not between 4 and 60 then
    raise exception 'La referencia debe tener entre 4 y 60 caracteres.';
  end if;

  v_pass := public.qg_today_pass(v_uid);

  if v_pass.status::text = 'pagado' then
    raise exception 'El pase de hoy ya está pagado.';
  end if;

  -- Solo se REPORTA la referencia; Central verifica el pago.
  update public.courier_daily_passes
     set payment_reference = btrim(p_reference)
   where id = v_pass.id;
end;
$$;

create or replace function public.courier_update_location(
  p_latitude double precision,
  p_longitude double precision,
  p_heading double precision default null,
  p_speed double precision default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_lkey uuid := public.qg_courier_key('public.courier_locations'::regclass, v_uid);
  v_hkey uuid := public.qg_courier_key('public.location_history'::regclass, v_uid);
begin
  if v_lkey is null
     or not exists (select 1 from public.courier_profiles where user_id = v_uid) then
    raise exception 'No tienes un perfil de repartidor.' using errcode = '42501';
  end if;

  if p_latitude not between -90 and 90 or p_longitude not between -180 and 180 then
    raise exception 'Ubicación inválida.';
  end if;

  insert into public.courier_locations (courier_id, latitude, longitude, heading, speed, updated_at)
  values (v_lkey, p_latitude, p_longitude, p_heading, p_speed, now())
  on conflict (courier_id) do update
     set latitude = excluded.latitude,
         longitude = excluded.longitude,
         heading = excluded.heading,
         speed = excluded.speed,
         updated_at = now();

  -- Historial: como máximo un punto por minuto.
  if not exists (
    select 1 from public.location_history
    where courier_id = v_hkey and recorded_at > now() - interval '60 seconds'
  ) then
    insert into public.location_history (courier_id, latitude, longitude)
    values (v_hkey, p_latitude, p_longitude);
  end if;

  -- Si hay servicios esperando repartidor, intenta asignarlos ahora.
  begin
    perform public.qg_assign_pending_requests();
  exception when others then
    null;
  end;
end;
$$;

create or replace function public.courier_my_services(p_history boolean default false)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_akey   uuid := public.qg_courier_key('public.service_request_assignments'::regclass, auth.uid());
  v_result jsonb;
begin
  select coalesce(jsonb_agg(x.item order by x.created_at desc), '[]'::jsonb)
    into v_result
  from (
    select
      r.created_at,
      to_jsonb(r) || jsonb_build_object(
        'service_name', ds.name,
        'accepted_at', a.accepted_at,
        'requester_name', coalesce(bp.commercial_name, p.full_name),
        'requester_phone', p.phone
      ) as item
    from public.service_request_assignments a
    join public.service_requests r on r.id = a.service_request_id
    join public.delivery_services ds on ds.id = r.delivery_service_id
    left join public.profiles p on p.id = r.requester_id
    left join public.business_profiles bp on bp.user_id = r.requester_id
    where a.courier_id = v_akey
      and (
        (not p_history and a.active and r.status::text not in ('completado', 'cancelado'))
        or (p_history and (not a.active or r.status::text in ('completado', 'cancelado')))
      )
    order by r.created_at desc
    limit 100
  ) x;

  return v_result;
end;
$$;

-- Asignación activa del repartidor para un servicio (bloquea la fila del servicio).
create or replace function public.qg_lock_my_assignment(p_request uuid)
returns public.service_requests
language plpgsql
security definer
set search_path = public
as $$
declare
  v_akey uuid := public.qg_courier_key('public.service_request_assignments'::regclass, auth.uid());
  v_req  public.service_requests;
begin
  select r.* into v_req
  from public.service_requests r
  join public.service_request_assignments a on a.service_request_id = r.id
  where r.id = p_request and a.courier_id = v_akey and a.active
  for update of r;

  if not found then
    raise exception 'Este servicio no está asignado a ti.' using errcode = '42501';
  end if;

  return v_req;
end;
$$;

create or replace function public.courier_accept_service(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req  public.service_requests := public.qg_lock_my_assignment(p_request_id);
  v_akey uuid := public.qg_courier_key('public.service_request_assignments'::regclass, auth.uid());
begin
  if v_req.status::text <> 'asignado' then
    raise exception 'El servicio no está en espera de aceptación.';
  end if;

  update public.service_request_assignments
     set accepted_at = now()
   where service_request_id = p_request_id and courier_id = v_akey and active;

  update public.service_requests set status = 'aceptado' where id = p_request_id;
end;
$$;

create or replace function public.courier_advance_service(p_request_id uuid, p_next_status text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req public.service_requests := public.qg_lock_my_assignment(p_request_id);
begin
  if not (
       (v_req.status::text = 'aceptado'  and p_next_status = 'en_camino')
    or (v_req.status::text = 'en_camino' and p_next_status in ('recogido', 'en_entrega'))
    or (v_req.status::text = 'recogido'  and p_next_status = 'en_entrega')
  ) then
    raise exception 'Cambio de estado no permitido.';
  end if;

  if p_next_status = 'en_camino' then
    update public.service_requests set status = 'en_camino' where id = p_request_id;
  else
    update public.service_requests set status = 'en_entrega' where id = p_request_id;
  end if;
end;
$$;

-- Devuelve {ok:false, reason, attempts_left} si el código falla (para poder
-- contar los intentos sin que se revierta la transacción).
drop function if exists public.courier_confirm_delivery(uuid, text, text);
create or replace function public.courier_confirm_delivery(
  p_request_id uuid,
  p_code text,
  p_photo_path text,
  p_payment_received boolean
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req   public.service_requests := public.qg_lock_my_assignment(p_request_id);
  v_akey  uuid := public.qg_courier_key('public.service_request_assignments'::regclass, auth.uid());
  v_code  public.service_delivery_codes;
begin
  if not coalesce(p_payment_received, false) then
    raise exception 'Confirma que recibiste el pago antes de completar el servicio.';
  end if;

  if v_req.status::text <> 'en_entrega' then
    raise exception 'Primero debes marcar que vas a entregar.';
  end if;

  if p_photo_path is null
     or p_photo_path not like (auth.uid()::text || '/%')
     or char_length(p_photo_path) < 10 then
    raise exception 'La fotografía de evidencia es obligatoria.';
  end if;

  select * into v_code
  from public.service_delivery_codes
  where service_request_id = p_request_id
  for update;

  if not found then
    raise exception 'El servicio no tiene código de entrega.';
  end if;

  if v_code.attempts >= 5 then
    return jsonb_build_object('ok', false, 'reason', 'locked', 'attempts_left', 0);
  end if;

  if v_code.code <> btrim(coalesce(p_code, '')) then
    update public.service_delivery_codes
       set attempts = attempts + 1
     where service_request_id = p_request_id;

    return jsonb_build_object(
      'ok', false,
      'reason', 'invalid_code',
      'attempts_left', greatest(0, 4 - v_code.attempts)
    );
  end if;

  insert into public.service_delivery_confirmations
    (service_request_id, courier_id, confirmation_code, photo_path)
  values (p_request_id, v_akey, v_code.code, p_photo_path);

  update public.service_request_assignments
     set completed_at = now(), active = false
   where service_request_id = p_request_id and courier_id = v_akey and active;

  update public.service_requests
     set status = 'completado', payment_status = 'pagado', paid_at = now()
   where id = p_request_id;

  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.courier_update_vehicle(p_vehicle_type text, p_vehicle_plate text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if char_length(btrim(coalesce(p_vehicle_type, ''))) = 0
     or char_length(btrim(coalesce(p_vehicle_plate, ''))) < 3 then
    raise exception 'Completa el tipo de vehículo y la placa.';
  end if;

  update public.courier_profiles
     set vehicle_type = btrim(p_vehicle_type),
         vehicle_plate = upper(btrim(p_vehicle_plate))
   where user_id = auth.uid();

  if not found then
    raise exception 'No tienes un perfil de repartidor.' using errcode = '42501';
  end if;
end;
$$;

create or replace function public.courier_set_qr(
  p_qr_path text,
  p_provider text,
  p_reference text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_qr_path is null or p_qr_path not like (auth.uid()::text || '/%') then
    raise exception 'Ruta de archivo no válida.';
  end if;

  if p_provider not in ('Nequi', 'Daviplata', 'Bancolombia', 'Otro') then
    raise exception 'Billetera o banco no válido.';
  end if;

  update public.courier_profiles
     set qr_image_path = p_qr_path,
         qr_provider = p_provider,
         qr_reference = nullif(btrim(p_reference), '')
   where user_id = auth.uid();

  if not found then
    raise exception 'No tienes un perfil de repartidor.' using errcode = '42501';
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- 8. CENTRAL (todas validan is_central() en la base de datos)
-- ---------------------------------------------------------------------
create or replace function public.central_dashboard_stats()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();

  return jsonb_build_object(
    'users',      (select count(*) from public.profiles),
    'clients',    (select count(*) from public.profiles where role::text = 'cliente'),
    'businesses', (select count(*) from public.profiles where role::text = 'negocio'),
    'couriers',   (select count(*) from public.profiles where role::text = 'repartidor'),
    'services',   (select count(*) from public.service_requests),
    'active',     (select count(*) from public.service_requests
                    where status::text in ('pendiente','pagado','asignado','aceptado','en_camino','recogido','en_entrega')),
    'completed',  (select count(*) from public.service_requests where status::text = 'completado'),
    'cancelled',  (select count(*) from public.service_requests where status::text = 'cancelado'),
    'revenue',    (select coalesce(sum(service_price), 0) from public.service_requests where status::text = 'completado'),
    'couriers_available', (select count(*) from public.courier_profiles where available),
    'couriers_busy',      (select count(distinct courier_id) from public.service_request_assignments where active),
    'pending_approvals',
      (select count(*) from public.business_profiles where verification_status::text = 'pendiente')
      + (select count(*) from public.courier_profiles where verification_status::text = 'pendiente'),
    'open_incidents', (select count(*) from public.incidents where status = 'abierta')
  );
end;
$$;

create or replace function public.central_list_users(p_role text)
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

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', p.id,
           'full_name', p.full_name,
           'email', p.email,
           'phone', p.phone,
           'role', p.role::text,
           'active', p.active,
           'role_profile_id', coalesce(cp.id, bp.id),
           'verification_status', coalesce(cp.verification_status::text, bp.verification_status::text),
           'business_name', bp.commercial_name,
           'vehicle', nullif(concat_ws(' · ', cp.vehicle_type, cp.vehicle_plate), ''),
           'address', case p.role::text
             when 'negocio' then bp.address
             when 'cliente' then (
               select ca.address
               from public.customer_addresses ca
               where ca.user_id = p.id
               order by ca.is_default desc, ca.updated_at desc
               limit 1
             )
             else null
           end,
           'service_count', case p.role::text
             when 'repartidor' then (
               select count(distinct r.id)
               from public.service_request_assignments a
               join public.service_requests r on r.id = a.service_request_id
               where a.courier_id = public.qg_courier_key(
                 'public.service_request_assignments'::regclass, p.id
               )
                 and r.status::text = 'completado'
             )
             else (
               select count(*)
               from public.service_requests r
               where r.requester_id = p.id
             )
           end,
           'courier_rating', case when p.role::text = 'repartidor' then coalesce((
             select avg(rating.stars)::numeric
             from public.service_request_ratings rating
             where rating.courier_id = public.qg_courier_key(
               'public.service_request_ratings'::regclass, p.id
             )
           ), 0) else null end,
           'courier_rating_count', case when p.role::text = 'repartidor' then (
             select count(*)
             from public.service_request_ratings rating
             where rating.courier_id = public.qg_courier_key(
               'public.service_request_ratings'::regclass, p.id
             )
           ) else 0 end
         ) order by p.created_at desc), '[]'::jsonb)
    into v_result
  from public.profiles p
  left join public.courier_profiles cp on cp.user_id = p.id
  left join public.business_profiles bp on bp.user_id = p.id
  where p.role::text = p_role;

  return v_result;
end;
$$;

create or replace function public.central_set_user_active(p_user_id uuid, p_active boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_has_trigger boolean;
begin
  perform public.qg_require_central();

  if p_user_id = auth.uid() then
    raise exception 'No puedes desactivar tu propia cuenta.';
  end if;

  v_has_trigger := exists (
    select 1 from pg_trigger
    where tgrelid = 'public.profiles'::regclass
      and tgname = 'protect_profile_security_fields_trigger'
  );

  -- El trigger bloquea cambios directos de "active"; aquí lo hace Central de forma controlada.
  if v_has_trigger then
    execute 'alter table public.profiles disable trigger protect_profile_security_fields_trigger';
  end if;

  update public.profiles set active = p_active where id = p_user_id;

  if v_has_trigger then
    execute 'alter table public.profiles enable trigger protect_profile_security_fields_trigger';
  end if;

  if not p_active then
    update public.courier_profiles set available = false where user_id = p_user_id;
  end if;
end;
$$;

create or replace function public.central_set_verification(
  p_role text,
  p_profile_id uuid,
  p_status text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid;
begin
  perform public.qg_require_central();

  if p_status not in ('pendiente', 'aprobado', 'rechazado') then
    raise exception 'Estado no válido.';
  end if;

  if p_role = 'repartidor' then
    if p_status = 'aprobado' then
      update public.courier_profiles set verification_status = 'aprobado'
       where id = p_profile_id returning user_id into v_user;
    elsif p_status = 'rechazado' then
      update public.courier_profiles set verification_status = 'rechazado', available = false
       where id = p_profile_id returning user_id into v_user;
    else
      update public.courier_profiles set verification_status = 'pendiente', available = false
       where id = p_profile_id returning user_id into v_user;
    end if;
  elsif p_role = 'negocio' then
    if p_status = 'aprobado' then
      update public.business_profiles set verification_status = 'aprobado'
       where id = p_profile_id returning user_id into v_user;
    elsif p_status = 'rechazado' then
      update public.business_profiles set verification_status = 'rechazado'
       where id = p_profile_id returning user_id into v_user;
    else
      update public.business_profiles set verification_status = 'pendiente'
       where id = p_profile_id returning user_id into v_user;
    end if;
  else
    raise exception 'Rol no válido.';
  end if;

  if v_user is null then
    raise exception 'Perfil no encontrado.';
  end if;

  begin
    insert into public.notifications (user_id, title, body, type)
    values (
      v_user,
      case p_status when 'aprobado' then 'Cuenta aprobada' else 'Cuenta no aprobada' end,
      case p_status
        when 'aprobado' then 'Central aprobó tu cuenta. Ya puedes usar QueueGo.'
        else 'Central no aprobó tu cuenta. Comunícate con QueueGo.'
      end,
      'cuenta'
    );
  exception when others then
    null;
  end;
end;
$$;

create or replace function public.central_list_services(
  p_status text default null,
  p_limit int default 100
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

  select coalesce(jsonb_agg(x.item order by x.created_at desc), '[]'::jsonb)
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
    left join public.profiles cu on cu.id = public.qg_courier_user(la.courier_id)
    where p_status is null
       or (p_status = 'activos'
           and r.status::text in ('pendiente','pagado','asignado','aceptado','en_camino','recogido','en_entrega'))
       or r.status::text = p_status
    order by r.created_at desc
    limit least(coalesce(p_limit, 100), 500)
  ) x;

  return v_result;
end;
$$;

create or replace function public.central_list_couriers()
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

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', cp.id,
           'name', p.full_name,
           'available', cp.available,
           'verification_status', cp.verification_status::text,
           'active_services', (
              select count(*) from public.service_request_assignments a
              where a.active
                and a.courier_id = public.qg_courier_key('public.service_request_assignments'::regclass, cp.user_id)
           ),
           'pass_id', pass.id,
           'pass_status', pass.status::text,
           'pass_reference', pass.payment_reference,
           'latitude', loc.latitude,
           'longitude', loc.longitude,
           'location_updated_at', loc.updated_at
         ) order by cp.available desc, p.full_name), '[]'::jsonb)
    into v_result
  from public.courier_profiles cp
  join public.profiles p on p.id = cp.user_id
  left join public.courier_daily_passes pass
    on pass.courier_id = public.qg_courier_key('public.courier_daily_passes'::regclass, cp.user_id)
   and pass.service_date = public.qg_pass_date()
  left join public.courier_locations loc
    on loc.courier_id = public.qg_courier_key('public.courier_locations'::regclass, cp.user_id)
  where cp.verification_status::text = 'aprobado';

  return v_result;
end;
$$;

create or replace function public.central_confirm_courier_pass(p_pass_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();

  update public.courier_daily_passes
     set status = 'pagado', paid_at = now()
   where id = p_pass_id and status::text <> 'pagado';

  if not found then
    raise exception 'El pase no existe o ya estaba pagado.';
  end if;
end;
$$;

create or replace function public.central_get_settings()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();
  return jsonb_build_object('daily_pass_amount', public.qg_daily_pass_amount());
end;
$$;

create or replace function public.central_set_daily_pass_amount(p_amount numeric)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();

  if p_amount is null or p_amount <= 0 or p_amount > 1000000 then
    raise exception 'Valor no válido.';
  end if;

  update public.payroll_settings set daily_amount = p_amount where is_active;

  if not found then
    raise exception 'No hay configuración activa de pase diario.';
  end if;
end;
$$;

create or replace function public.central_list_delivery_services()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();

  return (
    select coalesce(jsonb_agg(to_jsonb(ds) order by ds.name), '[]'::jsonb)
    from public.delivery_services ds
  );
end;
$$;

create or replace function public.central_update_delivery_service(
  p_id uuid,
  p_name text,
  p_base_price numeric,
  p_price_per_km numeric,
  p_included_minutes int,
  p_extra_interval_minutes int,
  p_extra_interval_price numeric,
  p_is_active boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();

  if char_length(btrim(coalesce(p_name, ''))) = 0
     or p_base_price < 0 or p_price_per_km < 0 or p_extra_interval_price < 0
     or p_included_minutes < 0 or p_extra_interval_minutes < 0 then
    raise exception 'Valores no válidos.';
  end if;

  update public.delivery_services
     set name = btrim(p_name),
         base_price = p_base_price,
         price_per_km = p_price_per_km,
         included_minutes = p_included_minutes,
         extra_interval_minutes = p_extra_interval_minutes,
         extra_interval_price = p_extra_interval_price,
         is_active = p_is_active
   where id = p_id;

  if not found then
    raise exception 'Servicio no encontrado.';
  end if;
end;
$$;

create or replace function public.central_list_incidents()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();

  return (
    select coalesce(jsonb_agg(jsonb_build_object(
             'id', i.id,
             'service_request_id', i.service_request_id,
             'reporter_name', coalesce(p.full_name, ''),
             'description', i.description,
             'status', i.status,
             'created_at', i.created_at
           ) order by (i.status = 'abierta') desc, i.created_at desc), '[]'::jsonb)
    from public.incidents i
    left join public.profiles p on p.id = i.reported_by
  );
end;
$$;

create or replace function public.central_resolve_incident(p_incident_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.qg_require_central();

  update public.incidents
     set status = 'resuelta', resolved_at = now()
   where id = p_incident_id and status = 'abierta';
end;
$$;

-- Central: reintenta la asignación AUTOMÁTICA de los servicios que esperan
-- repartidor (no elige repartidores; aplica los mismos criterios automáticos).
create or replace function public.central_run_auto_assignment()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
  v_count int := 0;
begin
  perform public.qg_require_central();

  for r in
    select id from public.service_requests
    where status in ('pendiente', 'pagado')
    order by created_at
    limit 50
  loop
    if public.qg_assign_request(r.id) is not null then
      v_count := v_count + 1;
    end if;
  end loop;

  return jsonb_build_object('assigned', v_count);
end;
$$;

-- ---------------------------------------------------------------------
-- 9. STORAGE: acceso entre participantes a archivos privados
-- ---------------------------------------------------------------------

-- El solicitante de un servicio ACTIVO puede ver el QR del repartidor asignado.
create or replace function public.qg_can_view_courier_file(p_folder text)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_courier_user uuid;
begin
  begin
    v_courier_user := p_folder::uuid;
  exception when others then
    return false;
  end;

  return public.is_central() or exists (
    select 1
    from public.service_request_assignments a
    join public.service_requests r on r.id = a.service_request_id
    where r.requester_id = auth.uid()
      and public.qg_courier_user(a.courier_id) = v_courier_user
      and r.status::text in ('asignado','aceptado','en_camino','recogido','en_entrega')
  );
end;
$$;

-- El solicitante puede ver la evidencia de entrega de su servicio.
-- Ruta de la evidencia: <uid_repartidor>/<id_servicio>.jpg
create or replace function public.qg_can_view_evidence(p_name text)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_request uuid;
begin
  begin
    v_request := substring(p_name from '/([0-9a-fA-F-]{36})\.')::uuid;
  exception when others then
    return false;
  end;

  return public.is_central() or exists (
    select 1 from public.service_requests r
    where r.id = v_request and r.requester_id = auth.uid()
  );
end;
$$;

drop policy if exists courier_qr_participants_select on storage.objects;
create policy courier_qr_participants_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'courier-qr'
    and public.qg_can_view_courier_file((storage.foldername(name))[1])
  );

drop policy if exists evidence_participants_select on storage.objects;
create policy evidence_participants_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'delivery-evidence'
    and public.qg_can_view_evidence(name)
  );

-- ---------------------------------------------------------------------
-- 10. PERMISOS: solo usuarios autenticados pueden ejecutar las funciones de la app
-- ---------------------------------------------------------------------
do $$
declare
  f record;
begin
  for f in
    select p.oid::regprocedure as sig
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in (
        'ensure_role_profile',
        'business_get_my', 'business_update_info', 'business_set_logo',
        'service_tracking_info', 'requester_cancel_service', 'report_incident',
        'requester_rate_courier',
        'courier_get_dashboard', 'courier_set_availability', 'courier_report_pass_payment',
        'courier_my_rating',
        'courier_update_location', 'courier_my_services', 'courier_accept_service',
        'courier_advance_service', 'courier_confirm_delivery', 'courier_update_vehicle',
        'courier_set_qr',
        'central_dashboard_stats', 'central_list_users', 'central_set_user_active',
        'central_set_verification', 'central_list_services', 'central_list_couriers',
        'central_confirm_courier_pass', 'central_get_settings',
        'central_set_daily_pass_amount', 'central_list_delivery_services',
        'central_update_delivery_service', 'central_list_incidents',
        'central_resolve_incident', 'central_run_auto_assignment'
      )
  loop
    execute format('revoke all on function %s from public, anon', f.sig);
    execute format('grant execute on function %s to authenticated', f.sig);
  end loop;

  -- Funciones auxiliares y de trigger: nunca se llaman desde la app.
  for f in
    select p.oid::regprocedure as sig
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in (
        'qg_courier_fk_target', 'qg_courier_key', 'qg_courier_user',
        'qg_require_central', 'qg_daily_pass_amount', 'qg_today_pass',
        'qg_lock_my_assignment', 'qg_create_delivery_code', 'qg_log_status_history',
        'qg_guard_service_request_insert', 'qg_notify_assignment'
      )
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;

  -- Las políticas RLS y Storage necesitan poder evaluar estas dos.
  for f in
    select p.oid::regprocedure as sig
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname in (
        'qg_is_courier_id', 'qg_courier_assigned_to',
        'qg_can_view_courier_file', 'qg_can_view_evidence'
      )
  loop
    execute format('revoke all on function %s from public, anon', f.sig);
    execute format('grant execute on function %s to authenticated', f.sig);
  end loop;
end
$$;

-- #####################################################################
-- PARTE 3: DATOS DE PRUEBA (configura Central, Cliente y Negocio si existen en Auth)
-- #####################################################################
-- Roles, perfiles y negocio de prueba.
-- Si todavía no los creaste, no hace nada.
do $$
declare
  u record;
begin
  for u in
    select au.id, au.email, d.role, d.full_name, d.doc, d.phone
    from auth.users au
    join (values
      ('central@queuego.test',    'central',    'Central QueueGo',    '1000000004', '3000000004'),
      ('cliente@queuego.test',    'cliente',    'Cliente QueueGo',    '1000000001', '3000000001'),
      ('negocio@queuego.test',    'negocio',    'Negocio QueueGo',    '1000000002', '3000000002')
    ) as d(email, role, full_name, doc, phone) on d.email = au.email
  loop
    insert into public.profiles
      (id, email, full_name, document_type, document_number, phone, role, active)
    values (u.id, u.email, u.full_name, 'CC', u.doc, u.phone, u.role, true)
    on conflict (id) do update
       set full_name = excluded.full_name,
           document_type = 'CC',
           document_number = excluded.document_number,
           phone = excluded.phone,
           role = excluded.role,
           active = true;

    if u.role = 'negocio' then
      insert into public.business_profiles
        (user_id, nit, legal_name, commercial_name, address, verification_status)
      values (u.id, '900000001-1', 'Negocio QueueGo S.A.S.', 'Negocio QueueGo',
              'Valledupar, Cesar', 'aprobado')
      on conflict (user_id) do update set verification_status = 'aprobado';

    end if;
  end loop;
end
$$;

commit;

-- ---------------------------------------------------------------------
-- VERIFICACIÓN (ejecútala después, por separado):
--   select email, role, active from public.profiles order by role;
--   select name, base_price from public.delivery_services order by name;
--   select id, public from storage.buckets
--     where id in ('avatars','business-logos','courier-qr','delivery-evidence');
-- ---------------------------------------------------------------------
