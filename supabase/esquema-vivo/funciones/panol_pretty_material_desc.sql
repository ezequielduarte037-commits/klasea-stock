CREATE OR REPLACE FUNCTION public.panol_pretty_material_desc(p_text text)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
declare
  s text;
begin
  s := btrim(regexp_replace(coalesce(p_text, ''), '\s+', ' ', 'g'));
  if s = '' then return s; end if;

  s := regexp_replace(s, '[“”″]', '"', 'g');
  s := regexp_replace(s, '[–—]', '-', 'g');
  s := regexp_replace(s, '\s*/\s*', '/', 'g');
  s := initcap(lower(s));

  -- palabras chicas
  s := regexp_replace(s, '\mDe\M', 'de', 'g');
  s := regexp_replace(s, '\mDel\M', 'del', 'g');
  s := regexp_replace(s, '\mLa\M', 'la', 'g');
  s := regexp_replace(s, '\mEl\M', 'el', 'g');
  s := regexp_replace(s, '\mLos\M', 'los', 'g');
  s := regexp_replace(s, '\mLas\M', 'las', 'g');
  s := regexp_replace(s, '\mPara\M', 'para', 'g');
  s := regexp_replace(s, '\mCon\M', 'con', 'g');
  s := regexp_replace(s, '\mSin\M', 'sin', 'g');
  s := regexp_replace(s, '\mPor\M', 'por', 'g');
  s := regexp_replace(s, '\mY\M', 'y', 'g');
  s := regexp_replace(s, '\mO\M', 'o', 'g');

  -- siglas / marcas / términos técnicos
  s := regexp_replace(s, '\mTv\M', 'TV', 'gi');
  s := regexp_replace(s, '\mLed\M', 'LED', 'gi');
  s := regexp_replace(s, '\mUsb\M', 'USB', 'gi');
  s := regexp_replace(s, '\mVhf\M', 'VHF', 'gi');
  s := regexp_replace(s, '\mPvc\M', 'PVC', 'gi');
  s := regexp_replace(s, '\mInox\M', 'inox', 'g');
  s := regexp_replace(s, '\mNmea([0-9]+)\M', 'NMEA\1', 'gi');
  s := regexp_replace(s, '\mRc([0-9])', 'RC\1', 'gi');
  s := regexp_replace(s, '\mRa([0-9])', 'RA\1', 'gi');
  s := regexp_replace(s, '\mNsx([0-9])', 'NSX\1', 'gi');
  s := regexp_replace(s, '\mJc([0-9]+)vt\M', 'JC\1VT', 'gi');
  s := regexp_replace(s, '\mDl([0-9]+)\M', 'DL\1', 'gi');

  -- unidades
  s := regexp_replace(s, '([0-9])\s*Mm\M', '\1 mm', 'gi');
  s := regexp_replace(s, '([0-9])\s*Cm\M', '\1 cm', 'gi');
  s := regexp_replace(s, '([0-9])\s*Mts\M', '\1 mts', 'gi');
  s := regexp_replace(s, '([0-9])\s*M²\M', '\1 m²', 'gi');
  s := regexp_replace(s, '([0-9])\s*M2\M', '\1 m²', 'gi');
  s := regexp_replace(s, '([0-9])\s*Kg\M', '\1 kg', 'gi');
  s := regexp_replace(s, '([0-9])\s*Lts\M', '\1 lts', 'gi');
  s := regexp_replace(s, '([0-9])\s*Ah\M', '\1 Ah', 'gi');
  s := regexp_replace(s, '([0-9])\s*V\M', '\1V', 'gi');
  s := regexp_replace(s, '([0-9])\s*W\M', '\1W', 'gi');
  s := regexp_replace(s, '([0-9])\s*Kw\M', '\1kW', 'gi');
  s := regexp_replace(s, '([0-9])\s*Btu\M', '\1 BTU', 'gi');
  s := regexp_replace(s, '([0-9])\s*Gph\M', '\1 GPH', 'gi');
  s := regexp_replace(s, '([0-9])\s*N\M', '\1N', 'gi');
  s := regexp_replace(s, '([0-9])\s*Lb\M', '\1 lb', 'gi');

  -- medidas con x
  s := regexp_replace(s, '([0-9])\s*X\s*([0-9])', '\1 x \2', 'g');

  return btrim(regexp_replace(s, '\s+', ' ', 'g'));
end;
$function$;
