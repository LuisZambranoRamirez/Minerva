# Runbook de observabilidad

## Implementación disponible

- logs JSON en formato Logstash mediante structured logging nativo de Spring Boot;
- `X-Request-ID` aceptado solo con caracteres seguros o generado como UUID;
- `requestId`, método y ruta en MDC;
- `/livez` y `/readyz` públicos sin detalles internos;
- `/actuator/prometheus` restringido a ADMIN;
- métricas HTTP y métricas de operaciones críticas de baja cardinalidad;
- reglas propuestas en `ops/prometheus/alerts.yml`.

Los logs no incluyen headers de autorización, cuerpos, query strings ni secretos.
Los errores inesperados registran el tipo de excepción, no su mensaje ni el
throwable completo, porque podrían contener credenciales o datos de entrada.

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
