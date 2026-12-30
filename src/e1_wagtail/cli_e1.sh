#!/usr/bin/env bash


# Valida un fichero de configuración y lo guarda como configuración activa.
define() {
    # Exige exactamente un argumento: la ruta del fichero .env.
    if [ "$#" -ne 1 ]; then
        printf 'Error: define requiere la ruta de un fichero .env.\n' >&2
        exit 1
    fi

    # Guarda la ruta recibida sin cargarla como código de shell.
    local env_file="$1"

    # Rechaza rutas que no correspondan a un fichero existente.
    if [ ! -f "$env_file" ]; then
        printf 'Error: el fichero indicado no existe o no es un fichero regular.\n' >&2
        exit 1
    fi

    # Comprueba presencia y valor no vacío de las once variables requeridas.
    local variable value
    for variable in PROJECT_NAME TEAM_ID TEAM_HASH SITE_TITLE APP_PORT \
        DJANGO_SECRET_KEY DJANGO_DEBUG ALLOWED_HOSTS DB_NAME DB_USER DB_PASSWORD; do
        # Rechaza variables repetidas: Docker Compose usaría la última.
        if [ "$(grep -c "^${variable}=" "$env_file")" -gt 1 ]; then
            printf 'Error: la variable %s está repetida.\n' "$variable" >&2
            exit 1
        fi
        value=$(grep -m 1 "^${variable}=" "$env_file" | cut -d= -f2-)
        if [ -z "$value" ]; then
            printf 'Error: falta la variable %s o está vacía.\n' "$variable" >&2
            exit 1
        fi
    done

    # Extrae los valores necesarios sin interpretar el fichero como código.
    local project_name team_id team_hash app_port secret_key db_password
    project_name=$(grep -m 1 '^PROJECT_NAME=' "$env_file" | cut -d= -f2-)
    team_id=$(grep -m 1 '^TEAM_ID=' "$env_file" | cut -d= -f2-)
    team_hash=$(grep -m 1 '^TEAM_HASH=' "$env_file" | cut -d= -f2-)
    app_port=$(grep -m 1 '^APP_PORT=' "$env_file" | cut -d= -f2-)
    secret_key=$(grep -m 1 '^DJANGO_SECRET_KEY=' "$env_file" | cut -d= -f2-)
    db_password=$(grep -m 1 '^DB_PASSWORD=' "$env_file" | cut -d= -f2-)

    # Verifica el prefijo del proyecto y el conjunto permitido de caracteres.
    if [[ ! "$project_name" =~ ^cdps-g06-[a-z0-9-]+$ ]]; then
        printf 'Error: PROJECT_NAME no cumple el formato asignado.\n' >&2
        exit 1
    fi

    # Comprueba que el identificador de equipo coincide con la ficha.
    if [ "$team_id" != "G06" ]; then
        printf 'Error: TEAM_ID no coincide con la ficha del equipo.\n' >&2
        exit 1
    fi

    # Comprueba que el hash de equipo coincide con la ficha.
    if [ "$team_hash" != "497d" ]; then
        printf 'Error: TEAM_HASH no coincide con la ficha del equipo.\n' >&2
        exit 1
    fi

    # Verifica primero que APP_PORT contiene únicamente dígitos.
    if [[ ! "$app_port" =~ ^[0-9]+$ ]]; then
        printf 'Error: APP_PORT debe ser un número entero.\n' >&2
        exit 1
    fi

    # Comprueba el rango solo después de confirmar que el puerto es numérico.
    if (( 10#$app_port < 18060 || 10#$app_port > 18069 )); then
        printf 'Error: APP_PORT está fuera del rango permitido.\n' >&2
        exit 1
    fi

    # Exige la longitud mínima de la clave sin mostrar su contenido.
    if [ "${#secret_key}" -lt 32 ]; then
        printf 'Error: DJANGO_SECRET_KEY no alcanza la longitud mínima.\n' >&2
        exit 1
    fi

    # Exige la longitud mínima de la contraseña sin mostrar su contenido.
    if [ "${#db_password}" -lt 12 ]; then
        printf 'Error: DB_PASSWORD no alcanza la longitud mínima.\n' >&2
        exit 1
    fi

    # Resuelve la carpeta del script para que el destino no dependa del directorio actual.
    local script_dir
    script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

    # Copia el fichero únicamente después de superar todas las validaciones.
    if ! cp -- "$env_file" "$script_dir/.active.env"; then
        printf 'Error: no se pudo guardar la configuración activa.\n' >&2
        exit 1
    fi

    # Confirma el resultado sin imprimir valores de configuración.
    printf 'Configuración validada y guardada en %s/.active.env\n' "$script_dir"
}


# Arranca los contenedores y comprueba la disponibilidad de Wagtail.
start() {
    # Localiza los ficheros del escenario.
    local script_dir
    script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

    local env_file="$script_dir/.active.env"
    local compose_file="$script_dir/compose.yaml"

    # Comprueba que existe una configuracion activa.
    if [ ! -f "$env_file" ]; then
        echo "Error: primero debes ejecutar define"
        return 1
    fi

    # Obtiene el nombre del proyecto y el puerto.
    local project_name app_port status_url
    project_name=$(grep '^PROJECT_NAME=' "$env_file" | cut -d= -f2-)
    app_port=$(grep '^APP_PORT=' "$env_file" | cut -d= -f2-)
    status_url="http://127.0.0.1:${app_port}/cdps-status"

    # Arranca los contenedores.
    echo "Arrancando Wagtail y PostgreSQL..."

    if ! docker compose --env-file "$env_file" \
        -f "$compose_file" -p "$project_name" up -d; then
        echo "Error al arrancar los contenedores"
        return 1
    fi

    # Espera a que Wagtail y PostgreSQL esten disponibles.
    echo "Esperando a que Wagtail este disponible..."

    local deadline=$((SECONDS + 90))
    local response http_code body

    while [ "$SECONDS" -lt "$deadline" ]; do
        response=$(curl -s --max-time 2 \
            -w '\n%{http_code}' "$status_url") || response=""

        http_code=$(echo "$response" | tail -n 1)
        body=$(echo "$response" | head -n -1)

        if [ "$http_code" = "200" ] &&
            echo "$body" | grep -Eq '"db_status"[[:space:]]*:[[:space:]]*"ok"'; then
            echo "Wagtail disponible y PostgreSQL operativo"
            return 0
        fi

        sleep 2
    done

    # Muestra los logs si no se consigue arrancar.
    echo "Error: Wagtail no esta disponible tras 90 segundos"

    docker compose --env-file "$env_file" \
        -f "$compose_file" -p "$project_name" logs --tail 50

    return 1
}

# Muestra el estado de los contenedores y de la aplicacion.
status() {
    # Localiza los ficheros del escenario.
    local script_dir
    script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

    local env_file="$script_dir/.active.env"
    local compose_file="$script_dir/compose.yaml"

    # Comprueba que existe una configuracion activa.
    if [ ! -f "$env_file" ]; then
        echo "Error: primero debes ejecutar define"
        return 1
    fi

    # Obtiene el nombre del proyecto y el puerto.
    local project_name app_port status_url
    project_name=$(grep '^PROJECT_NAME=' "$env_file" | cut -d= -f2-)
    app_port=$(grep '^APP_PORT=' "$env_file" | cut -d= -f2-)
    status_url="http://127.0.0.1:${app_port}/cdps-status"

    # Muestra el estado de los contenedores.
    echo "Estado de los contenedores:"

    docker compose --env-file "$env_file" \
        -f "$compose_file" -p "$project_name" ps -a || return 1

    # Consulta el estado de la aplicacion.
    echo "Estado de la aplicacion:"

    curl -sS -i --max-time 5 "$status_url"
}

# Detiene los contenedores sin eliminarlos.
stop() {
    # Localiza los ficheros del escenario.
    local script_dir
    script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

    local env_file="$script_dir/.active.env"
    local compose_file="$script_dir/compose.yaml"

    # Comprueba que existe una configuracion activa.
    if [ ! -f "$env_file" ]; then
        echo "Error: primero debes ejecutar define"
        return 1
    fi

    # Obtiene el nombre del proyecto.
    local project_name
    project_name=$(grep '^PROJECT_NAME=' "$env_file" | cut -d= -f2-)

    # Detiene los contenedores.
    echo "Deteniendo Wagtail y PostgreSQL..."

    docker compose --env-file "$env_file" \
        -f "$compose_file" -p "$project_name" stop || return 1

    echo "Contenedores detenidos correctamente"
    return 0
}

# Elimina el despliegue y opcionalmente los datos persistentes.
undefine() {
    # Localiza los ficheros del escenario.
    local script_dir
    script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

    local env_file="$script_dir/.active.env"
    local compose_file="$script_dir/compose.yaml"

    # Comprueba que existe una configuracion activa.
    if [ ! -f "$env_file" ]; then
        echo "Error: primero debes ejecutar define"
        return 1
    fi

    # Obtiene el nombre del proyecto.
    local project_name
    project_name=$(grep '^PROJECT_NAME=' "$env_file" | cut -d= -f2-)

    # Elimina el despliegue segun el argumento recibido.
    if [ "$#" -eq 0 ]; then
        echo "Eliminando el despliegue y conservando los datos..."

        docker compose --env-file "$env_file" \
            -f "$compose_file" -p "$project_name" down || return 1

    elif [ "$#" -eq 1 ] && [ "$1" = "--purge-volumes" ]; then
        echo "Eliminando el despliegue y los datos persistentes..."

        docker compose --env-file "$env_file" \
            -f "$compose_file" -p "$project_name" down -v || return 1

    else
        echo "Error: argumento no valido"
        return 1
    fi

    # Elimina la configuracion activa.
    rm "$env_file" || return 1

    echo "Despliegue eliminado correctamente"
    return 0
}



# Punto de entrada: permite añadir otros comandos en ramas separadas.
case "${1:-}" in
    define)
        shift
        define "$@"
        ;;
    start)
        start
        ;;
    status)
        status
        ;;
    stop)
        stop
        ;;
    undefine)
        shift
        undefine "$@"
        ;;
    *)
        printf 'Uso: %s {define <fichero.env>|start|status|stop|undefine [--purge-volumes]}\n' "$0" >&2
        exit 1
        ;;
esac