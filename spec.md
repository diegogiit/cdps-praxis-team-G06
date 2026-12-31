# Especificación Formal del Sistema — `TEAM-G06`

- **Escenario:** `E1_Containers`
- **Versión de especificación:** `v0.2`
- **Commit de diseño previo (Paso 0):** `9c5934c`
- **Estado del diseño previo:** `APROBADO`

## 1. Fronteras y parámetros del sistema
-  El sistema sirve para que cuando un navegador hace una petición de una pagina a nuestro ordenador, esta entre por uno de los puertos que tenemos designados (18060-18069) y esta petición se pase a Wagtail quien hará la web/pagina pero que no guarda los textos. Estos los consigue PostgreSQL, que es la base de datos, del volumen, que es la carpeta donde guarda los datos (que esta fuera del contenedor), y se los pasa a Wagtail.Tanto Wagtail como PostgreSQL son contenedores.
- Los puertos que tenemos designados son (18060 a 18069). Si el archivo trae otro puerto o ninguno, lo descarta, no enciende nada, avisa del motivo y termina con exit 1.
- define <fichero.env>: Antes de tocar Docker, valida el fichero de entorno comprobando que existe, que no falta ninguna variable obligatoria y que cumple las siguientes condiciones:
  - Reglas de la ficha (team_G06_params.yaml):
     - PROJECT_NAME: empieza por cdps-g06- y solo usa minúsculas, números y guiones.
     - TEAM_ID es G06, TEAM_HASH es 497d, APP_PORT es un número entero dentro del rango(18060-18069)
  - Otras reglas:
      - DJANGO_SECRET_KEY: 32 caracteres como mínimo, DB_NAME y DB_USER no pueden estar vacíos y DB_PASSWORD tiene 12 caracteres como mínimo.
  - Si falla cualquier comprobación, imprime claramente el motivo por pantalla y sale directamente       con exit 1 sin levantar ningún contenedor. Si está todo bien, guarda la configuración como           activa en .active.env.

## 2. Estados discretos y transiciones

| Estado | Precondición | Transición permitida | Postcondición esperada |
| :--- | :--- | :--- | :--- |
| `UNINITIALIZED` | Existe un archivo .env de configuración | `define` |Se valida el .env contra las reglas, se guarda como configuración activa en .active.env y no se enciende ningún contenedor. |
| `DEFINED` |.active.env existe y está validado | `start` | Se levantan los contenedores de PostgreSQL y Wagtail con .active.env y /cdps-status responde 200 OK. |
| `RUNNING` | Los contenedores de PostgreSQL y Wagtail están encendidos | `stop` | Se detienen ambos contenedores sin eliminarlos y todos los textos/datos siguen intactos en el volumen.|
| `STOPPED / RUNNING` | Existen contenedores o red del proyecto (con o sin ejecución activa) | `undefine` | Se eliminan los contenedores y la red manteniendo intactos los textos en el volumen.Si se usa --purge-volumes, también se borra el volumen y se pierden todos los datos. |

## 3. Invariantes formales (contratos verificables)

**Invariante 1 (Degradación):**
- Si se cae PostgreSQL la web/pagina responde ( «ahora mismo no puedo atenderte» = 503 ).
```text
 bd == caida ⇒ GET /cdps-status == 503
  ```
**Invariante 2 (Persistencia):**
- Tanto si se borra el contenedor de Wagtail como el de PostgreSQL, mientras no se borre el volumen entonces no se pierde nada ya que los datos estan en el volumen.
```text
 recreacion_contenedores ∧ volumen_bd == intacto ⇒ datos == conservados
  ```

## 4. Análisis de modos de fallo

| Dependencia / Recurso | Escenario de fallo | Qué podría romper el invariante | Mitigación declarativa exigida | Señal de telemetría |
| :--- | :--- | :--- | :--- | :--- |
| PostgreSQL | Se cae | Que /cdps-status no devuelva 503 (sino un 500 o un 200), o que se pierdan los textos al recrear el contenedor si falla el volumen| Se vuelve a encender el contenedor de PostgreSQL y Wagtail se recupera solo en la siguiente petición, sin reiniciarlo | GET /cdps-status devuelve 503 |
| Wagtail | Se cae | Que la web se quede caída del todo y no vuelva a levantarse sola | Si el proceso termina por un fallo, Docker lo vuelve a encender gracias a restart: unless-stopped. Si se para a mano (docker stop o docker kill), no lo reinicia y hay que encenderlo con start | Error de conexión en el navegador |
| Archivo .env | Mal escrito | Que se levanten los contenedores igualmente con un puerto que no toca o con variables vacías o mal puestas | No se enciende nada, escribirlo bien y reintentar | Mensaje de error por pantalla explicando qué regla falla y código de salida exit 1 |
| Volumen de PostgreSQL | Se borra | Que se pierdan todos los textos, aunque los contenedores funcionen bien | undefine conserva el volumen; solo se borra si se pide con --purge-volumes | cdps-g06-pgdata no aparece en docker volume ls |

## 5. Revisión del diseño previo (Paso 0)

- [x] Escrito y comiteado **antes** de pedir código a ningún LLM.
- [x] Validado en papel por todos los miembros del equipo.
- **Revisado por (docente):** `________________` | **Fecha:** `____-__-__`
