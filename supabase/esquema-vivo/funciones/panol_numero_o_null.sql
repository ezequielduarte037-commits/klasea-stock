CREATE OR REPLACE FUNCTION public.panol_numero_o_null(p_texto text)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case
    when replace(btrim(coalesce(p_texto, '')), ',', '.') ~ '^[0-9]+([.][0-9]+)?$'
      then replace(btrim(p_texto), ',', '.')::numeric
    else null
  end;
$function$;
