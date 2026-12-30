# Diario de Auditoría de Prompts (`PROMPT_JOURNAL.md`) — `TEAM-G06`

> Registrad aquí cada interacción relevante con un LLM como si fuera un registro de compilación. **No se penaliza usar IA; se penaliza aceptarla sin restricciones ni verificación.**

## Resumen acumulado (actualizar antes de la entrega)

- **Revisiones de `spec.md`:** `0`
- **Total de iteraciones de prompt:** `6`
- **Fallos de compilación/despliegue detectados:** `0`
- **Alucinaciones o bugs del modelo interceptados:** `4`

---

### `PJ-01` — Plantilla del Dockerfile de Wagtail
- **Fecha / Fase:** `2026-12-29` | `E1`
- **Modelo / Herramienta:** `GitHub Copilot Chat (VS Code, modo Ask), modelo Copilot Fusion`. Revisión con Claude.
- **Artefacto objetivo:** `src/e1_wagtail/Dockerfile`
- **Invariante o RQ de `spec.md` asociado:** `Sección 2, transición DEFINED -> start`

**Prompt enviado (con el README adjunto):**
```text
Dame una plantilla de Dockerfile con comentarios y huecos ___ para rellenarla yo con el readme adjuntado.
```

**Propuesta generada:** plantilla con python:3.12-slim, dependencias antes que el código, usuario sin privilegios, collectstatic con clave ficticia y entrypoint.sh.

**Evaluación crítica de la salida:**
- **¿Compiló / desplegó a la primera?** No se construyó: se descartó al revisarla.
- **Omisión detectada:** no da permisos al usuario sobre /app, como pide el enunciado.
- **Hipótesis de fallo:** el usuario 1000 no podrá escribir en /app.
- **Pruebas realizadas:** revisión línea a línea con el apartado 1.2 A.
- **Resultados:** falta un requisito. Hicimos una primera corrección a mano y vimos que el prompt no tenía restricciones.
- **Decisión razonada:** RECHAZAR y repetir la petición con restricciones explícitas.
- **Resultado tras verificación:** `FAIL -> ver PJ-02`

### `PJ-02` — Dockerfile con restricciones explícitas
- **Fecha / Fase:** `2026-12-29` | `E1`
- **Modelo / Herramienta:** `GitHub Copilot Chat (VS Code, modo Ask), modelo Copilot Fusion`. Prompt y revisión con ayuda de Claude.
- **Artefacto objetivo:** `src/e1_wagtail/Dockerfile`
- **Invariante o RQ de `spec.md` asociado:** `Sección 2, transición DEFINED -> start`

**Prompt enviado (extracto fiel con restricciones):**
```text
Actúa como ingeniero de sistemas con experiencia en Docker. Dame una plantilla de Dockerfile para una aplicación Wagtail (Django), con huecos ___ para rellenarla yo.

Contexto:
- El build se hace desde src/e1_wagtail y el código está en app/.
- WhiteNoise ya está configurado y sirve los estáticos con DJANGO_DEBUG=false.
- settings.py exige la variable DJANGO_SECRET_KEY para arrancar.

Restricciones obligatorias:
- Imagen base python:3.12-slim, nunca :latest.
- Instalar las dependencias de app/requirements.txt antes de copiar el código.
- Ejecutar python manage.py collectstatic --noinput al construir, con una clave ficticia solo para ese paso.
- Crear un usuario sin privilegios con UID 1000, dueño de /app, y cambiar a él con USER.
- Documentar el puerto 8000, en el que escucha Gunicorn.
- Arrancar con app/entrypoint.sh, que debe tener permiso de ejecución.
- No incluir secretos reales ni herramientas que no haya pedido.
- No escribir entrypoint.sh: lo haré aparte.

Formato:
- Un comentario por instrucción que explique por qué está.
- No rellenes los huecos ni me des las soluciones.
- Al final, dame el comando para construir la imagen con el nombre exacto cdps-wagtail:g06 y otro para comprobar que no se ejecuta como root.
```

**Propuesta generada:** plantilla similar a PJ-01, que ahora asigna /app al usuario 1000.

**Evaluación crítica de la salida:**
- **¿Compiló / desplegó a la primera?** `YES`, pero los permisos no eran correctos.
- **Omisión o patrón sobre-complejo detectado:** da los permisos de /app demasiado pronto, antes de que collectstatic cree la carpeta staticfiles. Tampoco fija el número del grupo (GID), y copia entrypoint.sh dos veces, aunque ya va dentro de app/.
- **Hipótesis de fallo:** chown solo cambia el dueño de lo que ya existe. Como staticfiles se crea después y lo crea root, creemos que se quedará a nombre de root y no de nuestro usuario.
- **Pruebas realizadas:** construimos las dos versiones y ejecutamos en cada una:
```bash
docker run --rm --entrypoint sh <imagen> -c 'id; ls -ld /app /app/staticfiles; touch /app/staticfiles/prueba && echo OK'
```
- **Resultados (propuesta de Copilot, con los huecos rellenos):**
```text
uid=1000(wagtail) gid=999(wagtail) groups=999(wagtail)
drwxr-xr-x 1 wagtail root 4096 Dec 29 12:12 /app
drwxr-xr-x 9 root    root 4096 Dec 29 12:12 /app/staticfiles
touch: cannot touch '/app/staticfiles/prueba': Permission denied
```
- **Correcciones aplicadas (manualmente):** chown -R al final, grupo con GID 1000 y un solo COPY del código.
- **Resultados (nuestra versión, cdps-wagtail:g06):**
```text
uid=1000(wagtail) gid=1000(wagtail) groups=1000(wagtail)
drwxr-xr-x 1 wagtail wagtail 4096 Dec 29 12:16 /app
drwxr-xr-x 1 wagtail wagtail 4096 Dec 29 12:16 /app/staticfiles
OK
```
- **Decisión razonada:** MODIFICAR. Cumple los requisitos principales, pero los permisos deben darse al final para cubrir todo /app.
- **Resultado tras verificación:** `PASS`


### `PJ-03` — Configuración de Docker Compose para Wagtail y PostgreSQL
- **Fecha / Fase:** `2026-12-29` | `E1`
- **Modelo / Herramienta:** `GitHub Copilot Chat (VS Code, modo Ask), modelo Copilot Fusion`. Prompt y revisión con ayuda de ChatGPT.
- **Artefacto objetivo:** `src/e1_wagtail/compose.yaml`
- **Invariante o RQ de `spec.md` asociado:** `persistencia de los datos y transición DEFINED -> start.`

**Prompt enviado (extracto fiel con restricciones):**
```text
Estoy trabajando en el fichero compose.yaml correspondiente al bloque E1 de la práctica CDPS-PRAXIS. Partiendo del enunciado, los parámetros asignados al equipo G06 y las decisiones recogidas en nuestro ADR-001, debo configurar los servicios de Wagtail y PostgreSQL. Guíame mediante preguntas e indicaciones para que pueda razonar qué elementos necesito y cómo configurarlos, y explícame la finalidad de cada elemento cuando tenga dudas.


Restricciones obligatorias:
- Utilizar las imágenes postgres:16-alpine y cdps-wagtail:g06.
- Respetar los nombres de los contenedores, la red y el volumen asignados al equipo G06.
- Externalizar las credenciales mediante variables de entorno.
- Publicar únicamente el puerto de Wagtail.
- Garantizar la persistencia de PostgreSQL.
- Evitar condiciones de carrera mediante healthcheck y depends_on: service_healthy.
- Aplicar la política de reinicio unless-stopped.
- No incorporar funcionalidades adicionales al enunciado.

Formato:
- Revisa las configuraciones que te vaya proponiendo e identifica posibles errores, justificando las correcciones necesarias.
- Indícame cómo verificar que mi configuración cumple los requisitos.
- Ayúdame a interpretar los resultados de las pruebas realizadas.
```

**Propuesta generada:** configuración de dos servicios, web y db, conectados mediante una red bridge dedicada, con un volumen persistente para PostgreSQL, credenciales externalizadas, política de reinicio unless-stopped y dependencia del servicio web respecto al estado saludable de db.

**Evaluación crítica de la salida:**
- **¿Compiló / desplegó a la primera?** `YES` para la validación de la configuración y el despliegue de PostgreSQL. Despliegue completo pendiente.
- **Omisión o patrón sobre-complejo detectado:** no se han detectado errores en las comprobaciones realizadas.
- **Hipótesis de fallo:** una indentación incorrecta podría invalidar el fichero YAML. Una asignación incorrecta de las variables de entorno podría impedir la conexión con PostgreSQL. La publicación del puerto 5432 expondría innecesariamente la base de datos.
- **Pruebas realizadas:** revisión de las variables de entorno utilizadas en settings.py y ejecución de los siguientes comandos:
```bash
docker compose --env-file config.valid.env config -q
docker compose --env-file config.valid.env -p cdps-g06-e1 up -d db
docker ps
docker compose --env-file config.valid.env -p cdps-g06-e1 down
```
- **Resultados:** configuración validada sin errores. Creación correcta del contenedor, la red y el volumen. PostgreSQL alcanzó el estado healthy y no publicó su puerto 5432 hacia el anfitrión.
```text
Up 57 seconds (healthy)   5432/tcp   postgres_cdps_06
```
El contenedor y la red se eliminaron correctamente mediante down, sin solicitar la eliminación del volumen.
- **Decisión razonada:** ACEPTAR. La configuración satisface los requisitos comprobados. 
- **Resultado tras verificación:** `PASS`.


### `PJ-04` — Automatización del despliegue mediante Bash
- **Fecha / Fase:** `2026-12-30` | `E1`
- **Modelo / Herramienta:** `GitHub Copilot Chat (VS Code, modo Ask), modelo Copilot Fusion`. Prompt y revisión con ayuda de ChatGPT.
- **Artefacto objetivo:** `src/e1_wagtail/cli_e1.sh`
- **Invariante o RQ de `spec.md` asociado:** `persistencia de los datos y transición DEFINED -> start.`

**Prompt enviado (extracto fiel con restricciones):**
```text
Estoy desarrollando el script de automatización cli_e1.sh correspondiente al bloque E1 de la práctica CDPS PRAXIS. Necesito implementar las funciones start, status, stop y undefine mediante Bash y Docker Compose.

La función define está siendo desarrollada por otro miembro del equipo, por lo que las funciones se implementarán y probarán inicialmente en un fichero provisional independiente.

Guíame mediante preguntas e indicaciones para que pueda razonar qué elementos añadir y cómo configurarlos, y explícame la finalidad de cada elemento cuando tenga dudas.


Restricciones obligatorias:
- Obtener el nombre del proyecto y el puerto de la aplicación directamente del fichero de configuración.
- Arrancar los servicios y comprobar la disponibilidad de
  Wagtail mediante el endpoint /cdps-status, verificando
  el código HTTP 200 y el estado de PostgreSQL.
- Establecer un tiempo de espera de 90 segundos durante
  la comprobación de disponibilidad.
- Permitir consultar el estado de los contenedores y de
  la aplicación.
- Detener los contenedores sin eliminar los recursos.
- Garantizar la conservación del volumen persistente,
  salvo cuando se indique explícitamente --purge-volumes.
- Gestionar los posibles errores mediante códigos de retorno.

Formato:
- Revisa las configuraciones que te vaya proponiendo e identifica posibles errores, justificando las correcciones necesarias.
- Indícame cómo verificar que mi configuración cumple los requisitos.
- Ayúdame a interpretar los resultados de las pruebas realizadas.
```

**Propuesta generada:** La IA propuso desarrollar un script Bash dividido en cuatro funciones independientes: start, status, stop y undefine. También propuso utilizar una estructura case para seleccionar la función correspondiente al comando introducido.

Para comprobar la disponibilidad de Wagtail, propuso un bucle de consultas periódicas al endpoint /cdps-status mediante curl,
verificando el código HTTP y el estado de PostgreSQL.

**Evaluación crítica de la salida:**
- **¿Compiló / desplegó a la primera?** `YES` La comprobación de sintaxis y el primer arranque del script provisional fueron satisfactorios.
- **Omisión o patrón sobre-complejo detectado:** La propuesta inicial leía los parámetros del fichero de configuración antes de comprobar su existencia. Además, se propusieron comprobaciones adicionales de argumentos y cálculos del tiempo restante que aumentaban innecesariamente la complejidad del código. No se detectaron fallos durante las pruebas de la versión corregida.
- **Hipótesis de fallo:** La aplicación podría no estar disponible inmediatamente después del arranque de los contenedores.
Además, una eliminación incorrecta del despliegue podría provocar la pérdida de los datos persistentes.
- **Pruebas realizadas:** 
```bash
  bash -n ~/cdps-e1-trabajo/cli_e1_sofia.sh
  bash ~/cdps-e1-trabajo/cli_e1_sofia.sh start
  bash ~/cdps-e1-trabajo/cli_e1_sofia.sh status
  bash ~/cdps-e1-trabajo/cli_e1_sofia.sh stop
  docker ps -a
  bash ~/cdps-e1-trabajo/cli_e1_sofia.sh undefine
  docker ps -a
  docker network ls
  docker volume ls

```
- **Resultados:** No se detectaron errores de sintaxis. PostgreSQL alcanzó el estado healthy y Wagtail respondió con HTTP 200, db_status: ok y la marca de agua G06-497d. La función stop detuvo ambos contenedores correctamente, conservándolos con estado Exited (0). La función undefine eliminó los contenedores y la red, conservando el volumen cdps-g06-pgdata.
- **Decisión razonada:** ACEPTAR. Se han integrado las cuatro funciones en el fichero definitivo cli_e1.sh, manteniendo la estructura de funciones independientes y variables locales utilizada por el otro miembro del equipo. Se ha conservado la implementación de define sin modificarla.
- **Pruebas adicionales tras la integración:**
```bash 
bash -n src/e1_wagtail/cli_e1.sh
bash src/e1_wagtail/cli_e1.sh define src/e1_wagtail/config.valid.env
bash src/e1_wagtail/cli_e1.sh start
bash src/e1_wagtail/cli_e1.sh status
bash src/e1_wagtail/cli_e1.sh stop
docker ps -a
bash src/e1_wagtail/cli_e1.sh undefine
docker ps -a
docker network ls
docker volume ls
```
- **Resultados tras la integración:**Las cinco operaciones funcionan correctamente en las pruebas realizadas. Se ha comprobado el arranque de los servicios, la disponibilidad de Wagtail, la parada ordenada de los contenedores y la eliminación del despliegue conservando el volumen persistente. Posteriormente, mediante la prueba E1-T6 del harness, se ha verificado también que la opción --purge-volumes elimina el volumen de PostgreSQL.
- **Resultado tras verificación:** `PASS` definitivo. Se han verificado las cinco operaciones y la eliminación opcional del volumen persistente.


### `PJ-05` — Función define de cli_e1.sh
- **Fecha / Fase:** `2026-12-30` | `E1`
- **Modelo / Herramienta:** `GitHub Copilot Chat (VS Code, modo Ask), modelo Copilot Fusion`.
- **Artefacto objetivo:** `src/e1_wagtail/cli_e1.sh`
- **Invariante o RQ de `spec.md` asociado:** `Sección 1 (reglas de define) y sección 2, transición UNINITIALIZED -> define`

**Prompt enviado (extracto fiel con restricciones):**
```text
Necesito solo la función define <fichero.env>. Las funciones start, status, stop y undefine las hace mi compañera: no las escribas.
Dame una plantilla comentada con huecos ___ para rellenarla yo, y explícame para qué sirve cada parte. No me des la solución completa.

Restricciones obligatorias:
- Validar todo antes de tocar Docker.
- Comprobar que se pasa un fichero y que existe.
- Comprobar que están y no están vacías las 11 variables de config.invalid.env.
- PROJECT_NAME empieza por cdps-g06- y solo usa [a-z0-9-].
- TEAM_ID es G06 y TEAM_HASH es 497d.
- APP_PORT es un número entero entre 18060 y 18069.
- DJANGO_SECRET_KEY tiene 32 caracteres o más y DB_PASSWORD 12 o más.
- Leer las variables con grep y cut, sin source.
- Si algo falla, explicar el motivo sin mostrar claves y terminar con exit 1.
- Si todo es válido, copiar el fichero a .active.env en la carpeta del script.
```

**Propuesta generada:** plantilla con una función define que valida en orden y corta en el primer error, huecos en los valores del equipo y un case final para añadir las demás órdenes.

**Evaluación crítica de la salida:**
- **¿Compiló / desplegó a la primera?** `YES`, la sintaxis era correcta, pero aceptaba variables repetidas.
- **Omisión o patrón sobre-complejo detectado:** lee cada variable con grep -m 1, que solo mira la primera aparición, y no comprueba si está repetida. Además, lee seis variables dos veces.
- **Hipótesis de fallo:** si APP_PORT aparece dos veces, define validará la primera, pero Docker Compose usará la última. Un puerto fuera de rango pasaría la validación.
- **Pruebas realizadas:** define con config.invalid.env, un nombre con mayúsculas, APP_PORT repetido (18060 y 80) y config.valid.env. Después, un fichero erróneo por cada regla: TEAM_ID, puerto no numérico, puerto fuera de rango, clave corta y contraseña corta.
- **Resultados (antes de corregir):** el fichero con el puerto repetido se aceptaba con exit 0.
- **Correcciones aplicadas (manualmente):** comprobación con grep -c dentro del for, que rechaza cualquier variable repetida.
- **Resultados (después de corregir):** todos los ficheros erróneos terminan con exit 1 y el válido con exit 0.
```text
Error: la variable APP_PORT está repetida.
exit=1
```
- **Evidencias:** `captures/e1/diario/define_puerto_repetido_antes.png` y `captures/e1/diario/define_puerto_repetido_despues.png`
- **Decisión razonada:** MODIFICAR. La estructura es válida, pero faltaba rechazar las variables repetidas.
- **Resultado tras verificación:** `PASS`


### `PJ-06` — Automatización de las pruebas de verificación E1
- **Fecha / Fase:** `2026-12-30` | `E1`
- **Modelo / Herramienta:** `GitHub Copilot Chat (VS Code, modo Ask), modelo Copilot Fusion`. Prompt y revisión con ayuda de ChatGPT.
- **Artefacto objetivo:** `harness.test`
- **Invariante o RQ de `spec.md` asociado:** Degradación controlada del servicio, persistencia de los datos y pruebas de verificación E1-T1 a E1-T6

**Prompt enviado (extracto fiel con restricciones):**
```text
Estoy desarrollando el fichero harness.test correspondiente al bloque E1 de la práctica CDPS PRAXIS. Debo completar el escenario E1 mediante Bash, automatizando las seis pruebas de verificación establecidas en el enunciado y comprobando el cumplimiento de los requisitos e invariantes definidos en spec.md.

Guíame mediante preguntas e indicaciones para que pueda razonar qué elementos añadir y cómo configurarlos, y explícame la finalidad de cada elemento cuando tenga dudas.

Restricciones obligatorias:

- Respetar los parámetros específicos asignados al equipo G06.
- Mantener la estructura original del fichero y no modificar los escenarios E2, E3 y E4.
- Reutilizar las operaciones del script cli_e1.sh siempre que sea posible.
-Comprobar las precondiciones necesarias antes de ejecutar las pruebas.
- Registrar los resultados mediante los veredictos PASS, FAIL e INCONCLUSA.
- Conservar las evidencias de ejecución en un fichero de log fechado dentro de telemetry/.
- Evitar la exposición de contraseñas y otros datos sensibles.

```
**Propuesta generada:** La IA propuso implementar las seis pruebas mediante comandos Docker, llamadas al CLI, consultas HTTP mediante curl y consultas SQL a PostgreSQL. Se mantuvo la función record_result del fichero original para registrar los veredictos de cada prueba.
**Evaluación crítica de la salida:**
- **¿Compiló / desplegó a la primera?** `YES` La comprobación de sintaxis y la primera ejecución completa de la versión revisada fueron satisfactorias.
- **Errores detectados:** Durante la revisión del código se identificó el uso incorrecto de break fuera de un bucle y la posibilidad de continuar ejecutando pruebas dependientes aunque hubiera fallado el arranque del servicio.
- **Hipótesis de fallo:** Las pruebas podrían generar resultados incorrectos si no se cumplen las precondiciones necesarias. Además, docker kill podría no provocar el reinicio automático de Wagtail.
- **Correcciones aplicadas:** Se sustituyeron las instrucciones break incorrectas por exit 1, se añadieron comprobaciones de las precondiciones y se evitó continuar con las pruebas dependientes cuando falla el arranque. 
- **Pruebas realizadas:** 
```bash
bash -n harness.test
SCENARIO=E1 bash harness.test
```
- **Resultados:** 
E1-T1: rechazo de la configuración incorrecta sin crear contenedores.
E1-T2: respuesta HTTP 200, marca de agua G06-497d y PostgreSQL operativo.
E1-T3: conservación de los datos tras eliminar y recrear los contenedores.
E1-T4: docker kill dejó el contenedor en estado Exited (137). Tras arrancarlo nuevamente y finalizar su proceso principal desde dentro, el contador de reinicios aumentó de 0 a 1 y el servicio se recuperó en aproximadamente 11 segundos.
E1-T5: respuesta HTTP 503 durante la caída de PostgreSQL y recuperación de HTTP 200 en aproximadamente 2 segundos.
E1-T6: eliminación completa de los contenedores, la red y el volumen persistente.
- **Decisión razonada:** ACEPTAR. Se han corregido los errores detectados durante la revisión.
- **Resultado tras verificación:** `PASS`. Total: 6 pruebas, 6 PASS, 0 FAIL y 0 INCONCLUSA.
- **Evidencia:** telemetry/chaos_E1_20261230T195246.log.

