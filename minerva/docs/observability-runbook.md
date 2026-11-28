# Runbook de observabilidad

## Implementación disponible

- logs JSON en formato Logstash mediante structured logging nativo de Spring Boot;
- `X-Request-ID` aceptado solo con caracteres seguros o generado como UUID;
- `requestId`, método y ruta en MDC;
- `/livez` y `/readyz` públicos sin detalles internos;
- `/actuator/prometheus` restringido a ADMIN;
- métricas HTTP y métricas de operaciones críticas de baja cardinalidad,
  incluyendo creación/cancelación del cliente, confirmación, preparación,
  despacho, cancelación, entrega y exportación de inventario;
- reglas propuestas en `ops/prometheus/alerts.yml`.

Los logs no incluyen headers de autorización, cuerpos, query strings ni secretos.
Los errores inesperados registran el tipo, los frames internos y los tipos de la
cadena de causas mediante `SafeLogException`. No copian mensajes, excepciones
suprimidas ni datos de entrada, porque podrían contener credenciales. Esto
mantiene diagnóstico técnico sin devolver ni persistir el mensaje sensible.

## Scraping autenticado

`/actuator/prometheus` requiere ADMIN y los JWT expiran. No existe todavía un
scraper activo en este repositorio. Al integrar Prometheus se debe crear una
cuenta técnica ADMIN exclusiva, guardar sus credenciales fuera del repositorio y
rotarlas. Un componente externo deberá obtener y renovar el JWT antes de expirar;
no se debe guardar un token estático de larga duración. Hasta implementar y
probar esa renovación, no corresponde afirmar monitoreo Prometheus continuo.

## Evidencia reproducible

1. Desplegar el commit evaluado.
2. Consultar `/livez` y `/readyz` y conservar el `X-Request-ID`.
3. Ingresar como ADMIN y consultar `/actuator/prometheus`.
4. Ejecutar una operación crítica en un ambiente de prueba.
5. Buscar `requestId` en los logs JSON.
6. Confirmar `minerva_business_operations_total` y su duración.
7. Registrar fecha, ambiente y commit.

El workflow de liveness es una sonda puntual. No demuestra disponibilidad
histórica ni alta disponibilidad. Las reglas de alerta no se consideran activas
hasta que exista un Prometheus/Alertmanager real que las cargue.
