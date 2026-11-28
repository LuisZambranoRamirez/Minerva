# 11. CAPÍTULO XI: GESTIÓN DE OPERACIONES E INCIDENTES

Minerva utiliza un proceso de incidentes orientado a restablecer pedidos,
ventas e inventario sin perder trazabilidad. Un usuario puede reportar una
incidencia mediante la plantilla de GitHub Issues y el equipo también puede
detectarla mediante `/livez`, `/readyz`, logs o métricas.

## 11.1. Proceso de gestión de incidentes

| Prioridad | Ejemplo | Respuesta objetivo | Resolución objetivo |
|---|---|---:|---:|
| P1 crítica | Aplicación o PostgreSQL inaccesible; riesgo para datos | 15 min | 2 h |
| P2 alta | Confirmación de pedidos o inventario inconsistente | 30 min | 4 h |
| P3 media | Lentitud o fallo de reportes | 2 h | 8 h |
| P4 baja | Error visual sin interrupción | 4 h | 24 h |

Los tiempos son objetivos y no resultados históricos. El flujo es: detección,
registro, clasificación, diagnóstico, contención, resolución, validación,
cierre y revisión de causa raíz. Los tickets P1 deben incluir una revisión
posterior y acciones preventivas.

Indicadores previstos: tiempo medio de atención, tiempo medio de recuperación,
porcentaje resuelto dentro del objetivo, incidentes P1 y reincidencia. Solo se
calcularán con tickets reales y marcas de tiempo verificables.

## 11.2. Evidencias de tickets y herramientas

Se dispone de una plantilla real en `.github/ISSUE_TEMPLATE/incident.yml` y de
formatos extendidos de solicitud y RFC en `minerva/docs/templates/`. Los tickets
deben registrar impacto, evidencia redactada, responsable, recuperación y
cierre. Una plantilla no demuestra que un incidente haya sido atendido; deben
adjuntarse Issues cerrados reales o simulaciones claramente identificadas.

Herramientas: GitHub Issues, Logback, Actuator, Micrometer/Prometheus, GitHub
Actions, JMeter, Railway y PostgreSQL.

# 12. CAPÍTULO XII: MONITOREO Y GESTIÓN DE EVENTOS

## 12.1. Estrategia y umbrales

La aplicación expone `/livez` y `/readyz` sin detalles internos. Las métricas
Prometheus requieren rol ADMIN. Los logs se emiten en JSON mediante structured
logging nativo de Spring Boot e incluyen un `requestId` seguro que también se
devuelve en `X-Request-ID`.

Minerva registra métricas de baja cardinalidad para crear y cancelar pedidos de
cliente, confirmar, preparar, despachar, cancelar y entregar pedidos internos y
exportar movimientos de inventario.
Cada operación se clasifica como `success`, `rejected` o `server_error` y se
mide su duración.

| Indicador | Umbral inicial | Acción |
|---|---|---|
| Latencia HTTP p95 | > 3 s durante 5 min | Revisar consultas, recursos y red |
| Errores 5xx | > 1 % durante 5 min | Abrir incidente y correlacionar logs |
| Target Prometheus | DOWN durante 2 min | Verificar servicio e infraestructura |
| Operación crítica con 5xx | Cualquier tasa sostenida | Escalar como incidente |

Las reglas reproducibles están en `ops/prometheus/alerts.yml`. El repositorio
no incluye un servidor Prometheus, Grafana ni Alertmanager; por eso las alertas
son configuración preparada y no deben presentarse como activas hasta que una
plataforma real las cargue y valide.

## 12.2. Políticas de eventos

- `DEBUG`: diagnóstico de autenticación sin imprimir tokens.
- `INFO`: operaciones normales y autenticadas.
- `WARN`: conflictos de integridad controlados.
- `ERROR`: fallos inesperados y operaciones críticas fallidas.

No se registran headers de autorización, cuerpos, query strings ni mensajes
completos de excepciones inesperadas. El detalle operativo se relaciona por
`requestId`. El runbook se encuentra en
`minerva/docs/observability-runbook.md`.

# 13. CAPÍTULO XIII: CONTINUIDAD DEL SERVICIO Y RESILIENCIA

## 13.1. Plan de recuperación

El procedimiento ante una falla grave es: confirmar el incidente, contener
escrituras si existe riesgo, identificar el último cambio, recuperar una versión
estable de la aplicación, restaurar datos solo cuando sea necesario, validar
Flyway y operaciones críticas, comunicar la recuperación y documentar la causa.

Un RTO o RPO solo puede declararse cumplido después de medir una restauración.
Hasta entonces, cualquier valor es un objetivo del plan y no un resultado.

## 13.2. Backups y disponibilidad

El workflow `PostgreSQL backup` instala el cliente PostgreSQL 17, exige TLS para
la conexión pública y ejecuta un `pg_dump` custom. Luego cifra el resultado
con AES-256-CBC/PBKDF2, calcula SHA-256 y conserva el artefacto durante 14 días.
Su ejecución programada solo está activa cuando el archivo y los secrets existen
en la rama predeterminada.

La restauración es deliberadamente manual y se realiza primero en una base
aislada. El script exige hash válido, confirmación que incluye base y host,
destino vacío y declaración explícita para un host remoto. Rechaza destinos que
parecen productivos o Railway. El procedimiento completo está en
`minerva/docs/backup-restore-runbook.md`.

La versión actual no demuestra múltiples réplicas, balanceo, failover ni rollback
automático; por tanto, no se presenta como alta disponibilidad. Los backups
administrados del proveedor y una copia independiente son recomendados como
defensa en profundidad.

# 14. CAPÍTULO XIV: CONCLUSIONES Y RECOMENDACIONES

## 14.1. Conclusiones

1. Minerva centraliza clientes, productos, pedidos, ventas e inventario sobre
   Java, Spring Boot y PostgreSQL.
2. Flyway, pruebas automatizadas y control de versiones mejoran la trazabilidad.
3. Los probes, métricas, logs JSON y request IDs proporcionan una base de
   observabilidad reproducible.
4. El backup programado y el restore protegido aportan mecanismos concretos de
   continuidad, pero requieren ejecuciones reales para demostrar RTO/RPO.
5. Una sonda puntual o una suite aislada no demuestra SLA, capacidad máxima ni
   alta disponibilidad.
6. El impacto de negocio debe medirse con datos reales; no corresponde afirmar
   reducciones o mejoras porcentuales sin una línea base.

## 14.2. Recomendaciones

1. Fusionar los workflows en la rama predeterminada y conservar sus ejecuciones.
2. Activar backups administrados del proveedor además de la copia cifrada.
3. Ejecutar trimestralmente una restauración en una base aislada.
4. Integrar las reglas con un Prometheus/Alertmanager real.
5. Medir latencia p95, errores, disponibilidad y operaciones de negocio.
6. Cerrar tickets reales y calcular MTTA/MTTR.
7. Incorporar staging antes de automatizar despliegue o rollback.
8. Evaluar réplicas solo después de medir demanda, costo y recuperación.

Las evidencias deben seguir `minerva/docs/evidence-guide.md`; no se incluyen
capturas ni resultados fabricados en este documento.
