# App de la TV de Oficina Técnica (Samsung Tizen)

La app no tiene lógica propia: abre a pantalla completa `https://klasea-stock.vercel.app/tv/<token>`,
evita que la tele se apague o ponga el protector, recarga si se corta internet y no se cierra con Atrás.
Toda la pantalla vive en el sistema (`src/features/pantallaTv/`) y los datos en la función
`supabase/functions/pantalla-tv`. Cambiar la pantalla no exige reinstalar la app.

- `app/`: `config.xml`, ícono y `index.plantilla.html` (con `__URL_TV__` en lugar del link).
- `token.local`: el token de la TV (no va al repo). Es el mismo que el secreto `PANTALLA_TV_TOKEN` de Supabase.
- `armar.mjs`: arma `build/` con el link verdadero. `node tools/tv-samsung/armar.mjs`

## Instalar en la tele

1. En la tele: Apps → en el control, 1 2 3 4 5 → Developer mode **On** → IP de la PC → apagar y prender.
2. En la PC, Tizen Studio con la extensión **TV Extensions** y **Samsung Certificate Extension**.
3. Certificate Manager → nuevo certificado **Samsung** (TV) → iniciar sesión con la cuenta Samsung →
   en el certificado de distribuidor, agregar el DUID de la tele (aparece al conectarla con `sdb`).
4. Desde la carpeta de tools de Tizen Studio:
   ```
   sdb connect <IP de la tele>
   tizen package -t wgt -s <perfil del certificado> -- C:\klasea-stock\tools\tv-samsung\build
   tizen install -n Logistica.wgt -t <nombre de la tele que muestra sdb devices> -- C:\klasea-stock\tools\tv-samsung\build
   ```
5. En la tele: Configuración → General → Administrador del sistema → apagado automático **Off**,
   y en Funciones inteligentes, **Autoejecutar última aplicación On** (así al prender vuelve a la app).

Si la tele anda lenta, cambiar el link a `.../tv/<token>?liviano=1` (sin animaciones continuas) y volver a armar.
Para cambiar el token: generar uno nuevo, `npx supabase secrets set PANTALLA_TV_TOKEN=...`, guardarlo en
`token.local`, volver a armar e instalar.
