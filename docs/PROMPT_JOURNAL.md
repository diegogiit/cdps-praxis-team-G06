# Diario de Auditoría de Prompts (`PROMPT_JOURNAL.md`) — `TEAM-G06`

> Registrad aquí cada interacción relevante con un LLM como si fuera un registro de compilación. **No se penaliza usar IA; se penaliza aceptarla sin restricciones ni verificación.**

## Resumen acumulado (actualizar antes de la entrega)

- **Revisiones de `spec.md`:** `0`
- **Total de iteraciones de prompt:** `2`
- **Fallos de compilación/despliegue detectados:** `0`
- **Alucinaciones o bugs del modelo interceptados:** `2`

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