CREATE OR REPLACE FUNCTION public.crear_usuario_admin(p_username text, p_password text, p_role text DEFAULT 'panol'::text, p_is_admin boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_email   TEXT;
  v_user_id UUID;
BEGIN
  v_email := lower(trim(p_username)) || '@klasea.local';

  -- Verificar si ya existe
  SELECT id INTO v_user_id
  FROM auth.users
  WHERE email = v_email;

  IF v_user_id IS NOT NULL THEN
    RAISE EXCEPTION 'El usuario "%" ya existe.', upper(p_username);
  END IF;

  -- Crear usuario en auth.users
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
    updated_at
  ) VALUES (
    '00000000-0000-0000-0000-000000000000',
    extensions.gen_random_uuid(),
    'authenticated',
    'authenticated',
    v_email,
    extensions.crypt(p_password, extensions.gen_salt('bf')),
    NOW(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    jsonb_build_object('username', upper(p_username), 'role', p_role),
    NOW(),
    NOW()
  )
  RETURNING id INTO v_user_id;

  -- Crear identidad
  INSERT INTO auth.identities (
    id,
    user_id,
    provider_id,
    identity_data,
    provider,
    last_sign_in_at,
    created_at,
    updated_at
  ) VALUES (
    extensions.gen_random_uuid(),
    v_user_id,
    v_email,
    jsonb_build_object('sub', v_user_id::text, 'email', v_email),
    'email',
    NOW(),
    NOW(),
    NOW()
  );

  -- Insertar en profiles (CAST al ENUM)
  INSERT INTO public.profiles (
    id,
    username,
    role,
    is_admin
  ) VALUES (
    v_user_id,
    upper(p_username),
    p_role::user_role,
    p_is_admin
  )
  ON CONFLICT (id) DO UPDATE
  SET
    username = upper(p_username),
    role = p_role::user_role,
    is_admin = p_is_admin;

  RETURN jsonb_build_object(
    'ok', true,
    'user_id', v_user_id,
    'email', v_email
  );

EXCEPTION
  WHEN OTHERS THEN
    RAISE EXCEPTION '%', SQLERRM;
END;
$function$;
