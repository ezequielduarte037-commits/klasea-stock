CREATE OR REPLACE FUNCTION public.panol_norm_text(p_text text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select regexp_replace(
    translate(
      lower(coalesce(p_text, '')),
      'áàäâãéèëêíìïîóòöôõúùüûñ',
      'aaaaaeeeeiiiiooooouuuun'
    ),
    '[[:space:]]+',
    ' ',
    'g'
  );
$function$;
