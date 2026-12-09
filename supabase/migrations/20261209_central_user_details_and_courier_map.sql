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
