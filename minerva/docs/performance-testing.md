# Pruebas de rendimiento seguras

Esta guía describe los planes JMeter versionados para Minerva. Los perfiles son
evidencia técnica controlada; sus resultados no demuestran por sí solos un SLA
histórico ni la capacidad máxima del sistema.

## Requisitos

- Apache JMeter 5.6.3 o compatible.
- Java compatible con la versión de JMeter instalada.
- Minerva iniciado localmente para los perfiles autenticados.
- `JMETER_HOME` apuntando a JMeter, o el comando `jmeter` disponible en `PATH`.

No guardes credenciales en archivos `.jmx`, scripts, capturas ni argumentos de
la terminal. El wrapper las obtiene de variables de entorno y elimina el archivo
temporal de propiedades al finalizar.

## Perfiles

| Perfil | Destino permitido | Operaciones | Límites |
|---|---|---|---|
| `public-smoke` | Local o remoto autorizado | `GET /`, `GET /livez`, `GET /readyz` | En remoto: 1 hilo × 1 iteración y máximo 30 segundos |
| `employee-readonly` | Solo localhost | Un login y consultas GET de productos, pedidos y movimientos | Hasta 50 hilos, 100 iteraciones y 600 segundos |
| `customer-readonly` | Solo localhost | Un login y consultas GET de catálogo y pedidos propios | Hasta 50 hilos, 100 iteraciones y 600 segundos |

Los perfiles autenticados realizan el login una sola vez en un `setUp Thread
Group`. El JWT extraído se publica como propiedad de JMeter y se reutiliza en
los hilos de lectura. No incluyen operaciones de creación, actualización,
confirmación, cancelación ni eliminación.

## Ejecución local

Smoke público:

```powershell
.\scripts\run-jmeter.ps1 -Profile public-smoke
```

Perfil de empleado:

```powershell
$env:MINERVA_JMETER_USERNAME = 'usuario-local-de-prueba'
$env:MINERVA_JMETER_PASSWORD = 'clave-local-de-prueba'

.\scripts\run-jmeter.ps1 `
  -Profile employee-readonly `
  -BaseUrl 'http://localhost:8080' `
  -Threads 5 `
  -Iterations 3 `
  -DurationSeconds 60
```

Perfil de cliente:

```powershell
$env:MINERVA_JMETER_USERNAME = 'cliente-local-de-prueba'
$env:MINERVA_JMETER_PASSWORD = 'clave-local-de-prueba'

.\scripts\run-jmeter.ps1 `
  -Profile customer-readonly `
  -BaseUrl 'http://localhost:8080' `
  -Threads 5 `
  -Iterations 3 `
  -DurationSeconds 60
```

Después de usar las credenciales, retiralas de la sesión:

```powershell
Remove-Item Env:MINERVA_JMETER_USERNAME -ErrorAction SilentlyContinue
Remove-Item Env:MINERVA_JMETER_PASSWORD -ErrorAction SilentlyContinue
```

## Smoke remoto

El único perfil remoto permitido es `public-smoke`. Requiere una confirmación
exacta del host y conserva los límites 1 × 1:

```powershell
.\scripts\run-jmeter.ps1 `
  -Profile public-smoke `
  -BaseUrl 'https://backend-production-48c8.up.railway.app' `
  -Threads 1 `
  -Iterations 1 `
  -DurationSeconds 30 `
  -ConfirmRemoteHost 'backend-production-48c8.up.railway.app'
```

Ejecutá este comando únicamente con autorización explícita. El wrapper bloquea
perfiles autenticados remotos, parámetros superiores al límite y confirmaciones
incompletas antes de iniciar JMeter.

## Evidencia generada

Cada ejecución crea un directorio ignorado por Git:

```text
minerva/tmp/jmeter/<fecha>-<perfil>/
├── results.jtl
├── jmeter.log
└── report/
    └── index.html
```

- `results.jtl`: resultados por muestra para análisis posterior.
- `jmeter.log`: diagnóstico técnico de la ejecución.
- `report/index.html`: reporte HTML de JMeter.

El archivo temporal `runtime.properties` puede contener credenciales y se
elimina en un bloque `finally`, incluso cuando JMeter devuelve un error.

## Interpretación responsable

Registrá como mínimo:

- fecha y ambiente;
- perfil y parámetros exactos;
- promedio, máximo y percentil 95;
- throughput;
- porcentaje de errores;
- recursos de aplicación y base de datos observados durante la prueba.

Una ejecución aislada no demuestra disponibilidad histórica, alta
disponibilidad ni capacidad máxima. Para establecer una línea base, repetí los
escenarios en condiciones controladas y comparables. Diferenciá respuestas
esperadas de negocio de errores HTTP 5xx o fallos de infraestructura.

## Prohibiciones

- No ejecutar perfiles autenticados contra Railway u otro host remoto.
- No modificar los JMX para agregar operaciones de escritura.
- No versionar JTL, logs, reportes HTML, propiedades temporales o credenciales.
- No presentar el monitor de `/livez` como prueba de un SLA.
