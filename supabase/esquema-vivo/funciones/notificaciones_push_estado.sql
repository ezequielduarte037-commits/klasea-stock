CREATE OR REPLACE FUNCTION public.notificaciones_push_estado()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_job boolean := false; v_vault boolean := false;
begin
  if to_regclass('cron.job') is not null then
    execute 'select exists(select 1 from cron.job where jobname=''klasea-notificaciones-push'' and active)' into v_job;
  end if;
  if to_regclass('vault.secrets') is not null then
    execute 'select count(distinct name)=2 from vault.secrets where name in (''notificaciones_push_project_url'',''notificaciones_push_cron_secret'')' into v_vault;
  end if;
  return jsonb_build_object('cronReady',v_job and v_vault and to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is not null);
end;
$function$;
