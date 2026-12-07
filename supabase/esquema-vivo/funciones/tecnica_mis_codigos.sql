CREATE OR REPLACE FUNCTION public.tecnica_mis_codigos()
 RETURNS TABLE(id uuid, codigo text, creado_at timestamp with time zone, vence_at timestamp with time zone, usado_at timestamp with time zone, anulado_at timestamp with time zone, estado text, tipo text, empleado text, panolero text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select * from (
    select c.id,
           case when c.usado_at is null and c.anulado_at is null and c.vence_at > now() then c.codigo end as codigo,
           c.creado_at, c.vence_at, c.usado_at, c.anulado_at,
           case when c.usado_at is not null then 'usado'
                when c.anulado_at is not null then 'anulado'
                when c.vence_at <= now() then 'vencido'
                else 'activo' end as estado,
           a.tipo, e.nombre::text as empleado, p.username::text as panolero
      from public.tecnica_codigos c
      left join public.tecnica_autorizaciones a on a.id = c.autorizacion_id
      left join public.rrhh_empleados e on e.id = a.empleado_id
      left join public.profiles p on p.id = a.actor_id
     where c.tecnico_id = auth.uid()
       and (c.usado_at is null and c.anulado_at is null and c.vence_at > now()
            or c.creado_at > now() - interval '7 days')
  ) x
  order by (x.estado = 'activo') desc, x.creado_at desc
  limit 40;
$function$;
