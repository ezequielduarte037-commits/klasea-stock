CREATE OR REPLACE FUNCTION public.crear_cliente_admin(p_email text, p_password text, p_nombre text, p_modelo text, p_nombre_barco text DEFAULT NULL::text, p_imagen text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid;
BEGIN
  -- Ver si ya existe el usuario en auth
  SELECT id INTO v_uid
  FROM auth.users
  WHERE email = p_email
  LIMIT 1;

  IF v_uid IS NULL THEN
    v_uid := gen_random_uuid();

    -- ── 1. Insertar en auth.users con todos los campos que Supabase requiere ──
    INSERT INTO auth.users (
      instance_id,
      id,
      aud,
      role,
      email,
      encrypted_password,
      email_confirmed_at,
      raw_app_meta_data,
      raw_user_meta_data,
      created_at,
      updated_at,
      confirmation_token,
      email_change,
      email_change_token_new,
      recovery_token
    ) VALUES (
      '00000000-0000-0000-0000-000000000000',
      v_uid,
      'authenticated',
      'authenticated',
      p_email,
      crypt(p_password, gen_salt('bf')),
      now(),                                        -- email ya confirmado (sin paso extra)
      '{"provider":"email","providers":["email"]}', -- requerido por Supabase Auth
      '{}',
      now(),
      now(),
      '', '', '', ''                                -- tokens vacíos
    );

    -- ── 2. Insertar en auth.identities (sin esto el login falla) ─────────────
    INSERT INTO auth.identities (
      id,
      user_id,
      identity_data,
      provider,
      last_sign_in_at,
      created_at,
      updated_at
    ) VALUES (
      gen_random_uuid(),
      v_uid,
      json_build_object('sub', v_uid::text, 'email', p_email)::jsonb,
      'email',
      now(),
      now(),
      now()
    );
  END IF;

  -- ── 3. Insertar / actualizar fila en clientes ─────────────────────────────
  INSERT INTO clientes (id, nombre_completo, modelo_barco, nombre_barco, imagen_unidad)
  VALUES (v_uid, p_nombre, p_modelo, p_nombre_barco, p_imagen)
  ON CONFLICT (id) DO UPDATE SET
    nombre_completo = EXCLUDED.nombre_completo,
    modelo_barco    = EXCLUDED.modelo_barco,
    nombre_barco    = EXCLUDED.nombre_barco,
    imagen_unidad   = EXCLUDED.imagen_unidad;

  RETURN v_uid;
END;
$function$;

CREATE OR REPLACE FUNCTION public.crear_cliente_admin(p_email text, p_password text, p_nombre text, p_modelo text, p_nombre_barco text DEFAULT NULL::text, p_imagen text DEFAULT NULL::text, p_obra_id uuid DEFAULT NULL::uuid, p_numero_unidad text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE v_uid uuid;
BEGIN
  SELECT id INTO v_uid FROM auth.users WHERE email = p_email LIMIT 1;
  IF v_uid IS NULL THEN
    INSERT INTO auth.users (
      instance_id, id, aud, role, email,
      encrypted_password, email_confirmed_at, created_at, updated_at
    ) VALUES (
      '00000000-0000-0000-0000-000000000000'::uuid,
      gen_random_uuid(), 'authenticated', 'authenticated', p_email,
      crypt(p_password, gen_salt('bf')), now(), now(), now()
    ) RETURNING id INTO v_uid;
  END IF;

  INSERT INTO clientes (id, nombre_completo, modelo_barco, nombre_barco, imagen_unidad, obra_id, numero_unidad)
  VALUES (v_uid, p_nombre, p_modelo, p_nombre_barco, p_imagen, p_obra_id, p_numero_unidad)
  ON CONFLICT (id) DO UPDATE SET
    nombre_completo = EXCLUDED.nombre_completo,
    modelo_barco    = EXCLUDED.modelo_barco,
    nombre_barco    = EXCLUDED.nombre_barco,
    imagen_unidad   = EXCLUDED.imagen_unidad,
    obra_id         = EXCLUDED.obra_id,
    numero_unidad   = EXCLUDED.numero_unidad;

  RETURN v_uid;
END; $function$;

CREATE OR REPLACE FUNCTION public.crear_cliente_admin(p_email text, p_password text, p_nombre text, p_modelo text, p_nombre_barco text DEFAULT NULL::text, p_imagen text DEFAULT NULL::text, p_obra_id uuid DEFAULT NULL::uuid, p_numero_unidad text DEFAULT NULL::text, p_username text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE v_uid uuid;
BEGIN
  SELECT id INTO v_uid FROM auth.users WHERE email = p_email LIMIT 1;
  IF v_uid IS NULL THEN
    INSERT INTO auth.users (
      instance_id, id, aud, role, email,
      encrypted_password, email_confirmed_at, created_at, updated_at
    ) VALUES (
      '00000000-0000-0000-0000-000000000000'::uuid,
      gen_random_uuid(), 'authenticated', 'authenticated', p_email,
      extensions.crypt(p_password, extensions.gen_salt('bf')),
      now(), now(), now()
    ) RETURNING id INTO v_uid;
  END IF;

  INSERT INTO clientes (id, nombre_completo, modelo_barco, nombre_barco, imagen_unidad, obra_id, numero_unidad)
  VALUES (v_uid, p_nombre, p_modelo, p_nombre_barco, p_imagen, p_obra_id, p_numero_unidad)
  ON CONFLICT (id) DO UPDATE SET
    nombre_completo = EXCLUDED.nombre_completo,
    modelo_barco    = EXCLUDED.modelo_barco,
    nombre_barco    = EXCLUDED.nombre_barco,
    imagen_unidad   = EXCLUDED.imagen_unidad,
    obra_id         = EXCLUDED.obra_id,
    numero_unidad   = EXCLUDED.numero_unidad;

  RETURN v_uid;
END; $function$;

CREATE OR REPLACE FUNCTION public.crear_cliente_admin(p_username text, p_password text, p_nombre text, p_modelo text, p_nombre_barco text DEFAULT NULL::text, p_imagen text DEFAULT NULL::text, p_obra_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid   uuid;
  v_email text;
BEGIN
  v_email := lower(trim(p_username)) || '@klasea.client';

  -- ¿Ya existe?
  SELECT id INTO v_uid FROM auth.users WHERE email = v_email LIMIT 1;

  IF v_uid IS NULL THEN
    v_uid := gen_random_uuid();

    INSERT INTO auth.users (
      instance_id, id, aud, role, email,
      encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data,
      created_at, updated_at,
      confirmation_token, email_change, email_change_token_new, recovery_token
    ) VALUES (
      '00000000-0000-0000-0000-000000000000',
      v_uid, 'authenticated', 'authenticated', v_email,
      crypt(p_password, gen_salt('bf')),
      now(),
      '{"provider":"email","providers":["email"]}', '{}',
      now(), now(),
      '', '', '', ''
    );

    -- CRÍTICO: sin esta fila el login falla con "credenciales inválidas"
    INSERT INTO auth.identities (
      id, user_id, identity_data, provider,
      last_sign_in_at, created_at, updated_at
    ) VALUES (
      gen_random_uuid(), v_uid,
      json_build_object('sub', v_uid::text, 'email', v_email)::jsonb,
      'email',
      now(), now(), now()
    );
  END IF;

  -- Insertar / actualizar fila en clientes
  INSERT INTO clientes (
    id, username, nombre_completo, modelo_barco,
    nombre_barco, imagen_unidad, obra_id
  ) VALUES (
    v_uid, lower(trim(p_username)), p_nombre, p_modelo,
    p_nombre_barco, p_imagen, p_obra_id
  )
  ON CONFLICT (id) DO UPDATE SET
    username        = EXCLUDED.username,
    nombre_completo = EXCLUDED.nombre_completo,
    modelo_barco    = EXCLUDED.modelo_barco,
    nombre_barco    = EXCLUDED.nombre_barco,
    imagen_unidad   = EXCLUDED.imagen_unidad,
    obra_id         = EXCLUDED.obra_id;

  RETURN v_uid;
END;
$function$;
