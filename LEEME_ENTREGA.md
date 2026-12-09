# QueueGo · Entrega completa (app + backend)

## Qué cambió respecto a la entrega 1
- Negocio, Repartidor y Central completos (paneles, aprobación, pase diario, QR, entrega con código + foto).
- Seguimiento del servicio con línea de tiempo, mapa, código de entrega y QR del repartidor.
- Registro público de cliente / negocio; Central invita y aprueba repartidores.
- Backend completo en `supabase/queuego_backend_completo.sql` y función segura para invitaciones.
- Pruebas (`test/`), documentación (`README.md`, `docs/`) y UML (`docs/uml/*.puml`).

## Instalación (en este orden)
1. **Copia de seguridad** de tu carpeta `queuego`.
2. Copia encima: `pubspec.yaml`, `lib/`, `assets/`, `test/`, `docs/`, `supabase/`, `README.md`.
   (El zip ya incluye `supabase_config.dart`, `app_theme.dart` y el logo; si borraste tu `lib/` no pierdes nada.)
   Crea tu `.env` a partir de `.env.example`.
3. Reemplaza `android/app/src/main/AndroidManifest.xml` por el de este zip.
4. **Borra** estos archivos antiguos si existen: `lib/models/order.dart`, `lib/models/product.dart`,
   `lib/services/order_service.dart`, `lib/services/auth_service.dart`, `lib/services/service_request_service.dart`.
5. `.gitignore`: agrega una línea con `.env` (y `git rm --cached .env` si ya se había subido).
6. **Supabase (proyecto nuevo o vacío):**
   a) Authentication > Users > Add user > Create new user: crea `central@queuego.test`,
      `cliente@queuego.test` y `negocio@queuego.test`.
   b) SQL Editor > New query > pega `supabase/queuego_backend_completo.sql` completo > Run.
   c) Desde la raíz del proyecto, ejecuta `supabase login`, `supabase link --project-ref TU_PROJECT_REF`
      y `supabase functions deploy invite-courier`; configura SMTP para enviar los correos.
   d) Para proyectos existentes, aplica las migraciones
      `20261209_public_courier_invites.sql` y `20261209_tracking_and_ratings.sql`,
      y despliega la función; no ejecutes el backend completo sobre datos existentes.
7. Supabase > Authentication > URL Configuration > Redirect URLs: `queuego://login-callback`.
8. Google OAuth (Cloud Console + Providers > Google), pasos en `README.md`.
9. `flutter clean`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run`.

## Para "juntar las URL"
Solo necesitas en `.env`: `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY`, y las dos URL de
redirección (la de la app `queuego://login-callback` y la de Google
`https://TU-PROYECTO.supabase.co/auth/v1/callback`).
