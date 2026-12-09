# QueueGo

Plataforma de **domicilios, mensajería y servicios logísticos** (recoger y entregar, mensajería,
pago de facturas, consignaciones y compras). Los clientes y negocios solicitan el servicio y
**QueueGo asigna automáticamente al repartidor**. Proyecto académico en Flutter + Supabase.

## Tecnologías
- Flutter / Dart (Material 3, modo claro / oscuro / sistema, responsive)
- Supabase: Auth (correo y Google), PostgreSQL con RLS, Storage, funciones RPC `SECURITY DEFINER`
- geolocator + geocoding (GPS), flutter_map + OpenStreetMap (mapas sin claves), image_picker,
  permission_handler, url_launcher

## Roles
| Rol | Qué hace |
|---|---|
| Cliente | Solicita servicios, sigue el servicio (estado, mapa, código de entrega), perfil, direcciones, métodos de pago, historial |
| Negocio | Igual que el cliente + gasto mensual, reportes y datos/logo del negocio (requiere aprobación de Central) |
| Repartidor | Disponibilidad con GPS, pase diario, servicios asignados, recogida/entrega con **código + fotografía**, QR de pago (invitado y aprobado por Central) |
| Central | Estadísticas globales, aprobar/rechazar, activar cuentas, supervisar servicios y asignaciones, tarifas, valor del pase, incidencias, reportes |

Central **no** se registra desde la app (se administra desde Supabase) y **no** asigna repartidores a mano.
El registro público solo permite clientes y negocios. Central invita repartidores desde Usuarios; el
perfil queda pendiente hasta que el repartidor acepte la invitación e inicie sesión, y Central lo aprueba.
Al cerrar una entrega, el repartidor confirma manualmente que recibió el pago en efectivo o QR; no hay
pasarela bancaria integrada. El cliente puede calificar una sola vez cuando la entrega y ese pago figuran
confirmados.

## Interfaz
Sistema visual neón propio (`lib/widgets/neon/`): fondo con degradados, tarjetas de cristal (`GlassCard`),
botones con aro de colores que gira al presionar (`NeonButton` / `NeonPressable`), mosaicos de menú
(`ActionTile`), barra de navegación flotante, mini inicio animado (`SplashScreen`) y presentación de 3
pantallas la primera vez (`OnboardingScreen`). Los paneles usan mosaicos y carruseles para no depender
de listas largas con scroll. Modo oscuro por defecto; se cambia en Perfil > Apariencia.

## Pantallas de acceso
Login, registro, recuperación y cambio de contraseña comparten un diseño propio: tarjeta oscura con borde de
degradado y ola morada (`AuthCard` / `AuthHeader`), campos de cristal y botón degradado azul-magenta.
"Recordarme" guarda solo el correo (nunca la contraseña).

## Direcciones (estilo Rappi)
- Al escribir una dirección aparecen **sugerencias** (Photon / OpenStreetMap, sin clave de API).
- **Mi ubicación** escribe la dirección actual en texto (nunca coordenadas).
- **Ubicar en mapa** abre un mapa con pin fijo: se mueve el mapa y abajo aparece la dirección.
- El buscador está detrás de `PlaceSearchService` (DIP): se puede cambiar por Google Places sin tocar pantallas.
- Limitación: OpenStreetMap tiene pocos números de casa en Colombia; si una dirección exacta no sale, se
  ubica con el mapa. Para mayor precisión se puede integrar Google Places (requiere clave de API y facturación).

## Instalación
1. `flutter pub get`
2. Crea el archivo `.env` en la raíz (NO se sube a Git, está en `.gitignore`):
   ```
   SUPABASE_URL=https://TU-PROYECTO.supabase.co
   SUPABASE_PUBLISHABLE_KEY=tu_clave_publishable
   ```
   Nunca uses ni pegues la clave `service_role` en la app.
3. En un proyecto nuevo o vacío, crea los usuarios de prueba Central, Cliente y Negocio
   (Authentication > Users) y ejecuta `supabase/queuego_backend_completo.sql` en el SQL Editor.
   Para un proyecto existente, aplica las migraciones
   `supabase/migrations/20261209_public_courier_invites.sql` y
   `supabase/migrations/20261209_tracking_and_ratings.sql` en lugar de volver a ejecutar
   el script completo. Después de tener el esquema base instalado, aplica también
   `supabase/migrations/20261209_central_company_settings_and_services.sql` para habilitar
   la información de la Central, la creación de servicios, los reportes por periodo y
   la constancia de servicios del repartidor.
4. Desde la raíz del proyecto, inicia sesión y vincula el proyecto con Supabase CLI:
   `supabase login` y `supabase link --project-ref TU_PROJECT_REF`.
   Luego despliega `supabase functions deploy invite-courier`. La función usa
   `SUPABASE_SERVICE_ROLE_KEY` solo en el entorno de Supabase; nunca la agregues a la app.
   Configura SMTP para que Supabase pueda enviar las invitaciones.
5. Supabase > Authentication > URL Configuration > Redirect URLs: agrega `queuego://login-callback`.
6. Google OAuth: crea un cliente OAuth *web* en Google Cloud con el URI
   `https://TU-PROYECTO.supabase.co/auth/v1/callback` y pega Client ID/Secret en
   Supabase > Authentication > Providers > Google.
7. `flutter run` (Android). Pruebas: `flutter test`.
8. Release: `flutter build apk --release --obfuscate --split-debug-info=build/symbols`
   (verifica que el `buildType release` tenga `isMinifyEnabled = true` para R8).

## Arquitectura (por capas, sin sobrearquitecturar)
```
screens (UI)  ->  Fachadas  ->  Repositorios (abstracciones)  ->  Supabase
                     |               ^
                     v               |
                 patrones      Adapters (JSON -> modelos)
```
- `lib/screens`: solo UI y estado local de pantalla. No importan Supabase.
- `lib/patterns/structural/facade`: `QueueGoFacade`, `CourierFacade`, `BusinessFacade`, `CentralFacade`.
- `lib/repositories`: interfaces + implementaciones Supabase (único lugar con tablas y RPC).
- `lib/core/di/service_locator.dart`: único lugar donde se eligen implementaciones concretas.
- `lib/models`, `lib/services` (GPS, permisos, imágenes, mapas), `lib/core` (constantes, tema, utilidades).

## Patrones de diseño (dónde están)
| Patrón | Archivo | Uso real |
|---|---|---|
| Abstract Factory | `patterns/creational/abstract_factory/menu_factory.dart` | Cada rol crea su familia: menú de navegación + bienvenida |
| Factory Method | `patterns/creational/factory_method/service_factory.dart` | Cada tipo de servicio construye sus etiquetas, íconos y ayudas |
| Adapter | `patterns/structural/adapter/supabase_adapter.dart` | JSON de Supabase -> modelos Dart |
| Facade | `patterns/structural/facade/*.dart` | Las pantallas hablan con una fachada, no con Supabase |
| Strategy | `patterns/behavioral/strategy/pricing_strategy.dart` | Tarifa fija / por distancia / por tiempo (vista previa de precio) |
| Observer | `patterns/behavioral/observer/order_observer.dart` | Reacciona a cambios de estado del servicio (Inicio y Seguimiento) |

## SOLID
- **S**: cada clase una responsabilidad (`LocationService` solo GPS, `PermissionService` solo permisos,
  cada repositorio una entidad, cada adapter un modelo).
- **O**: nuevo servicio = nuevo `ServiceTypeCreator`; nueva tarifa = nueva regla en `PricingStrategySelector`;
  nuevo rol = nueva `RoleUiFactory`. Sin tocar pantallas.
- **L**: cualquier `XRepository` concreto sustituye a su abstracción (las fachadas solo usan interfaces).
- **I**: interfaces pequeñas por dominio (Auth, Perfil, Direcciones, Pagos, Notificaciones, Storage, Courier, Central...).
- **D**: fachadas y pantallas dependen de abstracciones; `ServiceLocator` inyecta las implementaciones.

## Antipatrones evitados (antes -> después)
| Antipatrón | Antes (acoplado) | Después |
|---|---|---|
| God Object | Un servicio con auth + pedidos + GPS | 4 fachadas por área + servicios y repositorios separados |
| Spaghetti code | Lógica de Supabase dentro de los widgets | Widgets -> fachada -> repositorio |
| Hard coding | Tarifas, textos y claves en pantallas | `AppConstants`, tarifas en BD (Central las edita), claves en `.env` |
| Copy/Paste | Formularios y validaciones repetidos | `Validators`, `AppFeedback`, `ProfileMenuItem`, adapters |
| Tight coupling | Pantallas dependían de `Supabase.instance` | Solo `ServiceLocator` conoce Supabase |

## Seguridad (OWASP Mobile Top 10)
| Riesgo | Medida |
|---|---|
| M1 Uso inadecuado de credenciales | Solo clave *publishable* en la app; `.env` fuera de Git; `service_role` jamás en Flutter |
| M2 Cadena de suministro | Dependencias oficiales y versionadas; revisar con `flutter pub outdated` |
| M3 Autenticación/autorización insegura | Supabase Auth; RLS en todas las tablas; cada función RPC valida rol y propiedad en la BD; Central y repartidor no se pueden auto-asignar |
| M4 Validación de entrada | Validación en Flutter (UX) **y** en la BD (checks, funciones) |
| M5 Comunicación insegura | Solo HTTPS (`usesCleartextTraffic=false`) |
| M6 Privacidad | Permisos solo cuando se usan (ubicación, cámara); sin micrófono; QR y evidencias en buckets **privados** con URL firmada |
| M7 Protecciones binarias | Release con R8 + ofuscación (`--obfuscate`) |
| M8 Configuración insegura | `allowBackup=false`; sin logs sensibles (solo el tipo de error en debug); errores técnicos nunca se muestran |
| M9 Almacenamiento inseguro | Sin guardar contraseñas ni tokens propios (los maneja el SDK de Supabase) |
| M10 Criptografía insuficiente | Contraseñas gestionadas por Supabase Auth; códigos de entrega con límite de intentos |

## Pruebas
`flutter test` cubre: estrategias de precio, validaciones, formato de moneda y distancia, Observer,
Factory Method / Abstract Factory y reporte del negocio. Las pruebas de RLS y de flujo se hacen en
Supabase con los usuarios de prueba (ver el documento del backend) siguiendo `docs/PRUEBAS.md`.

## UML
Diagramas en `docs/uml/*.puml` (casos de uso, clases, secuencia, componentes, despliegue).
