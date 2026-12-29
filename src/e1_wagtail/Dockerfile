# Contexto de build: src/e1_wagtail; imagen: cdps-wagtail:g06
FROM python:3.12-slim

# Logs visibles y sin archivos .pyc.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Directorio de trabajo.
WORKDIR /app

# Primero las dependencias, para aprovechar la caché de capas.
COPY app/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Grupo y usuario sin privilegios, los dos con ID 1000.
RUN groupadd --system --gid 1000 wagtail \
    && useradd --system --uid 1000 --gid wagtail --no-create-home wagtail

# Código de la aplicación, incluido entrypoint.sh.
COPY app/ /app/

# Estáticos, con una clave ficticia solo para este paso.
RUN DJANGO_SECRET_KEY=solo-para-construir DJANGO_DEBUG=false python manage.py collectstatic --noinput

# Permisos al final, para incluir también staticfiles.
RUN chmod +x /app/entrypoint.sh && chown -R 1000:1000 /app

# Puerto de Gunicorn (EXPOSE no lo publica).
EXPOSE 8000

# Sin privilegios de root.
USER 1000

ENTRYPOINT ["/app/entrypoint.sh"]