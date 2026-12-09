begin;

alter table public.service_requests
  add column if not exists pickup_contact_name text,
  add column if not exists delivery_contact_name text;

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

revoke all on function public.create_service_request_with_contacts(
  text, uuid, text, double precision, double precision, text,
  double precision, double precision, text, text, text
) from public, anon;
grant execute on function public.create_service_request_with_contacts(
  text, uuid, text, double precision, double precision, text,
  double precision, double precision, text, text, text
) to authenticated;

commit;
