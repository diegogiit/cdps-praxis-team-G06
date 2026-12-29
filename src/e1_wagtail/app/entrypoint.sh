#!/bin/sh
# Si un comando falla, parar
set -e
# 1. Aplicar las migraciones de la base de datos
python manage.py migrate --noinput
# 2. Ajustar titulo del sitio
python manage.py init_cdps_site
# 3. Lanzar servidor
exec gunicorn cdps_cms.wsgi:application --bind 0.0.0.0:8000