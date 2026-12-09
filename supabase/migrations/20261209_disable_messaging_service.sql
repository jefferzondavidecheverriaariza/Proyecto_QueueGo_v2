update public.delivery_services
set is_active = false
where lower(trim(name)) in ('mensajería', 'mensajeria');
