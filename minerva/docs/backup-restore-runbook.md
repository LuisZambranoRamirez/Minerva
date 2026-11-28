# Runbook de backup y restauración de PostgreSQL

## Alcance y decisiones

El backup usa `pg_dump --format custom` porque permite validación y restauración
selectiva mediante `pg_restore`. El workflow cifra el archivo con AES-256-CBC,
PBKDF2-SHA256 y 200.000 iteraciones antes de subirlo como artefacto. El hash
SHA-256 detecta corrupción accidental, pero no sustituye una firma autenticada.
Se eligió el formato estructurado nativo
de Spring Boot para logs, evitando agregar un encoder externo.

El artefacto de GitHub es una copia académica y operativa de corto plazo, no
reemplaza la política de backups administrados del proveedor. Para producción se
recomienda activar también backups administrados y recuperación punto en tiempo.

## Secrets del workflow

- `RAILWAY_DATABASE_PUBLIC_URL`: URL pública/TCP de PostgreSQL. No usar la URL
  privada si el runner de GitHub no pertenece a la red de Railway.
- `BACKUP_ENCRYPTION_PASSWORD`: frase robusta y exclusiva para respaldos.

El workflow instala explícitamente `postgresql-client-17`, compatible con el
PostgreSQL 17 utilizado por las pruebas y esperado en Railway. `PGSSLMODE=require`
es obligatorio para la URL pública; los scripts solo permiten `prefer` en hosts
locales y exigen `require`, `verify-ca` o `verify-full` en destinos remotos.

El workflow falla si no hay clave de cifrado. Ninguno de los scripts imprime la
URL, el usuario ni la contraseña.

## Backup local controlado

```powershell
$env:BACKUP_DATABASE_URL = 'postgresql://usuario:clave@localhost:5432/minerva'
$env:MINERVA_BACKUP_ENCRYPTION_PASSWORD = '<clave-de-prueba>'
./scripts/backup-postgres.ps1 -RequireEncryption -RetentionDays 14
```

Cada backup genera el archivo cifrado y un `.sha256`. La retención local elimina
solo archivos `minerva-*.dump*` anteriores al periodo configurado dentro del
directorio de salida.

## Restauración segura

La restauración:

- requiere una confirmación exacta `RESTORE <base>@<host>`;
- bloquea destinos remotos salvo `-AllowRemote`;
- solo admite ambientes declarados `local`, `test` o `staging`;
- rechaza hosts cuyo nombre parezca productivo o Railway;
- exige hash SHA-256 válido;
- exige una base de destino vacía;
- nunca usa `--clean` ni elimina objetos existentes.

Ejemplo sobre una base local aislada:

```powershell
$env:RESTORE_DATABASE_URL = 'postgresql://usuario:clave@localhost:5432/minerva_restore_test'
$env:MINERVA_BACKUP_ENCRYPTION_PASSWORD = '<clave-de-prueba>'
./scripts/restore-postgres.ps1 `
  -BackupPath './minerva/tmp/backups/minerva-minerva-<fecha>.dump.enc' `
  -ConfirmRestore 'RESTORE minerva_restore_test@localhost'
```

Después de restaurar se debe comprobar el historial de Flyway, conteos de tablas
críticas, autenticación, catálogo, pedidos e inventario. Registrar fecha, commit,
RTO observado, backup utilizado y resultado. Un RTO/RPO solo puede declararse
cumplido después de esta prueba.

## Validación sin red

```powershell
./scripts/test-operations-static.ps1
```

Esta validación parsea scripts y revisa guardas esenciales. No contacta una base
de datos, Railway ni ningún host remoto.
