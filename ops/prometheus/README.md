# Alertas de Prometheus para Minerva

`alerts.yml` contiene reglas reproducibles, pero este repositorio **no opera un
servidor Prometheus, Grafana ni Alertmanager**. Las reglas deben importarse en la
plataforma de monitoreo elegida y validarse allí antes de afirmar que generan
notificaciones.

El scraper debe autenticarse contra `GET /actuator/prometheus` con un JWT de una
cuenta técnica ADMIN de mínimo privilegio. No guardes el JWT en este repositorio.

Métricas prioritarias:

- `http_server_requests_seconds_*`: tasa de errores y latencia p95;
- `minerva_business_operations_total`: resultado de crear/confirmar/cancelar/
  entregar pedidos y exportar inventario;
- `minerva_business_operation_duration_seconds_*`: duración de esas operaciones.

Las etiquetas son de cardinalidad limitada (`operation` y `outcome`). Nunca se
incluyen IDs de pedido, usuario, producto, request ID ni rutas sin normalizar.

Validación posterior en infraestructura:

1. comprobar que Prometheus puede autenticarse y scrapear;
2. ejecutar `promtool check rules ops/prometheus/alerts.yml`;
3. provocar el evento únicamente en un ambiente aislado;
4. verificar el estado pendiente y activo de la alerta;
5. documentar fecha, ambiente, commit y resultado.
