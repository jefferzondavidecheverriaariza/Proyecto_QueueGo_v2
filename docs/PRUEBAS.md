# Plan de pruebas manuales (extremo a extremo)

Usuarios de prueba: `central@queuego.test`, `cliente@queuego.test` y
`negocio@queuego.test` (contraseña: `QueueGo2026*`). El repartidor de prueba se crea
desde Central > Usuarios > Invitar.

## Autenticación y roles
1. Iniciar sesión con cada usuario de prueba: cada uno llega a su panel (Cliente nunca al de Central).
2. El registro público permite Cliente y Negocio, pero no Repartidor.
3. Central > Usuarios > Invitar: envía invitación a un repartidor; al aceptar y entrar, su cuenta queda pendiente.
4. Central > Usuarios > Repartidores > Aprobar: el repartidor puede entrar a su panel.
5. "¿Olvidaste tu contraseña?": llega el correo, el enlace abre la app y permite cambiar la contraseña.
6. "Continuar con Google": crea el perfil con rol cliente.

## Flujo principal
1. Repartidor: Perfil > Pase diario > reportar pago. Central > Panel > "Verificar pase".
2. Repartidor: Inicio > activar "Disponible" (acepta permiso de ubicación).
3. Cliente: Servicios > Recoger y entregar > llenar direcciones > resumen > confirmar.
4. Se asigna un repartidor automáticamente; el cliente ve el estado y la campana recibe avisos.
5. Repartidor: Servicios > Aceptar > Voy en camino a recoger > marcar pedido recogido
   (automáticamente queda en camino a la entrega) > Confirmar entrega, pago recibido,
   código del cliente y fotografía. El servicio queda "Completado" y el pago confirmado.
6. Cliente/Negocio: al completarse y confirmarse el pago, califica de 1 a 5 estrellas y
   selecciona si fue rápido y cuidadoso. El promedio aparece en el seguimiento y en el panel
   del repartidor; verificar que no permita calificar dos veces.
7. Cliente/Negocio: Actividad > historial; Negocio: Reportes.

## Seguridad (RLS)
- Cliente A no ve servicios, direcciones ni métodos de pago del cliente B.
- Negocio A no ve datos de negocio B.
- Repartidor solo ve servicios asignados a él; no ve a otros repartidores.
- Un cliente no puede llamar `central_*` (devuelve "Operación no permitida.").
- Un código de entrega incorrecto 5 veces bloquea la confirmación.
- Un negocio no aprobado no puede solicitar servicios aunque llame a la API directamente.
