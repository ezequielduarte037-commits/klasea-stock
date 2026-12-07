CREATE OR REPLACE FUNCTION public.panol_material_norm(p_text text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select btrim(
    regexp_replace(
      translate(
        lower(coalesce(p_text, '')),
        'áàäâãåéèëêíìïîóòöôõúùüûñç',
        'aaaaaaeeeeiiiiooooouuuunc'
      ),
      '\s+',
      ' ',
      'g'
    )
  );
$function$;
