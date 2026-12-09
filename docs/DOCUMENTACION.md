# QueueGo - Documentación académica

La arquitectura, patrones, SOLID, antipatrones y OWASP están en el `README.md`.
Los diagramas UML están en `docs/uml/`. El plan de pruebas en `docs/PRUEBAS.md`.

## Base de datos (resumen)
Tablas del backend original: `profiles`, `business_profiles`, `courier_profiles`, `delivery_services`,
`service_requests`, `service_request_assignments`, `courier_locations`, `location_history`,
`courier_daily_passes`, `payroll_settings`, `customer_addresses` (y las del modelo de pedidos).

Agregadas por las migraciones de este proyecto:
| Tabla | Para qué |
|---|---|
| `payment_methods` | Métodos de pago del usuario (efectivo / QR) |
| `notifications` | Campana de notificaciones (las crean triggers) |
| `chat_threads`, `chat_messages`, `chat_thread_reads` | Chats por servicio y canal persistente repartidor-Central |
| `service_delivery_codes` | Código de entrega (solo accesible por funciones) |
| `service_delivery_confirmations` | Evidencia: código, foto, repartidor y hora |
| `service_request_status_history` | Historial de estados |
| `incidents` | Incidencias para Central |
| `central_company_settings` | Datos legales y de contacto de la Central para reportes y constancias |

Funciones principales (todas `SECURITY DEFINER`, con validación de rol/propiedad dentro):
`courier_*` (disponibilidad, pase, ubicación, aceptar, avanzar, confirmar entrega, QR),
`central_*` (estadísticas, usuarios, aprobación, tarifas, pase, incidencias),
`service_tracking_info`, `requester_cancel_service`, `report_incident`, `ensure_role_profile`, `business_*`.

La migración `20261209_central_company_settings_and_services.sql` se aplica después
del esquema base. Habilita agregar servicios desde Central, consultar reportes de Central
por rango completo de fechas y generar PDFs desde los paneles. La constancia de servicios
del repartidor requiere que Central complete razón social, NIT, ciudad y datos de firma.
Esta configuración es para la única Central de esta versión; no implementa multi-Central.

## Estados del servicio
`pendiente -> pagado -> asignado -> aceptado -> en_camino (a recoger) -> recogido -> en_entrega (a entregar) -> completado`
(o `cancelado` mientras esté pendiente / pagado / asignado).

## Pagos
- Efectivo: se registra como efectivo.
- QR: se muestra el QR del repartidor asignado. Escanear NO verifica el pago: queda como pago reportado.
- Pase diario: el repartidor **reporta** la referencia y Central **verifica**; el pase vence a las 8:00 a. m.
  Es un mecanismo interno de QueueGo (no es PILA ni seguridad social).

## Limitaciones conocidas
- El GPS se reporta con la app abierta (no hay servicio en segundo plano).
- Los mensajes se actualizan en tiempo real cuando la app está abierta y crean avisos internos con contador de no leídos. Las notificaciones push del sistema cuando la app está cerrada requieren configuración nativa de Firebase, ausente de este workspace.
- No hay verificación automática de pagos QR (requeriría integración con la pasarela del banco).
