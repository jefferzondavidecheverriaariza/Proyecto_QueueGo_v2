begin;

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
alter table public.service_request_ratings enable row level security;
revoke all on public.service_request_ratings from public, anon, authenticated;
revoke insert, update, delete on public.service_requests from authenticated;
grant select on public.service_requests to authenticated;
revoke update (payment_status, paid_at) on public.service_requests from authenticated;
grant update (payment_method, payment_reference)
  on public.service_requests to authenticated;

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
    null;
  end;

  return new;
end;
$$;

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

revoke all on function public.requester_rate_courier(uuid, int, boolean, boolean)
  from public, anon;
grant execute on function public.requester_rate_courier(uuid, int, boolean, boolean)
  to authenticated;

revoke all on function public.courier_my_rating() from public, anon;
grant execute on function public.courier_my_rating() to authenticated;

revoke all on function public.courier_advance_service(uuid, text) from public, anon;
grant execute on function public.courier_advance_service(uuid, text) to authenticated;

revoke all on function public.courier_confirm_delivery(uuid, text, text, boolean)
  from public, anon;
grant execute on function public.courier_confirm_delivery(uuid, text, text, boolean)
  to authenticated;

commit;
