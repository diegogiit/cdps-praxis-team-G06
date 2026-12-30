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

# Punto de entrada: permite añadir otros comandos en ramas separadas.
case "${1:-}" in
    define)
        shift
        define "$@"
        ;;
    *)
        printf 'Uso: %s define <fichero.env>\n' "$0" >&2
        exit 1
        ;;
esac