---
name: arsii-urls-taxonomia
description: >
  Referencia de URLs, taxonomías de acceso y trazabilidad para aplicaciones ARSII Cloud del SII.
  Usa este skill cuando el usuario pregunte sobre: qué URL usar para acceder a una app en un ambiente,
  cómo armar la URL de frontend o backend, cómo acceder desde otro microservicio, cómo probar un
  endpoint en devx o cerx sin autenticación (URL de test), hostnames AWS, headers de sesión,
  cómo agregar trazabilidad extra (extensión) en logs, cómo configurar Fluentbit para trazabilidad,
  URL de trazabilidad, o cómo configurar vue.config.js para desarrollo local.
---

# URLs, Taxonomías y Trazabilidad — ARSII Cloud

## Taxonomía de URLs por Componente

### Frontend

| Componente | URL de acceso |
|------------|---------------|
| `{app}-ui` | `https://{servidor-apache}.sii.cl/{app}` |

### Backend — URLs según contexto

| Caso de uso | URL |
|-------------|-----|
| **Pruebas desde localhost** (SSL autofirmado) | `https://test-{ambiente}.sii.cl/test/{dominio}/{app}-ms/{path}` |
| **Pruebas desde localhost** (sin SSL) | `http://test-{ambiente}.sii.cl/test/{dominio}/{app}/{path}` |
| **Acceso interno** (otro microservicio o GW) | `http://{app}-ms:8080/{app}-ms` |
| **Desde frontend** (via App GW) | `https://{dominio}-{ambiente}.sii.cl/app/{app}` |
| **Desde terceros externos** (via Api GW) | `https://transversal-{ambiente}.sii.cl/api/{app}` |

> `{ambiente}` = `devx`, `cerx`, `prdx`

---

## Hostnames AWS

```
https://{dominio}-{ambiente}.w.sii.cl
```
(Nota la `.w.` — diferente al hostname normal `.sii.cl`)

> Solo accesibles desde la **red SII interna**, no por VPN.

---

## Configuración Test URL (localhost)

Editar el archivo `hosts` del equipo:
- Windows: `C:\Windows\System32\drivers\etc\hosts`
- Linux: `/etc/hosts`

```
10.30.132.41  test-devx.sii.cl  test-cerx.sii.cl
```

> ⚠️ **Nunca** referenciar `test-{ambiente}.sii.cl` desde `application.properties` de ambientes (devx, cerx, etc.) — solo para localhost.

---

## vue.config.js — Proxy para desarrollo local

```javascript
'/app/{app}': {
    target: 'http://localhost:8080',
    changeOrigin: true,
    secure: false,
    pathRewrite: {
        '^/app/{app}': '/{app}-ms'
    }
}
```

---

## Ejercicio de referencia rápida

Parámetros de ejemplo: `dominio=transversal`, `app=consultaasistentes`, `ambiente=devx`

| Caso | URL |
|------|-----|
| Acceso frontend | `https://pullinquedesa04.sii.cl/consultaasistentes` |
| Desde frontend → backend | `/app/consultaasistentes` |
| Desde otro backend | `http://consultaasistentes-ms:8080/consultaasistentes-ms` |
| Desde tercero externo | `https://transversal-devx.sii.cl/api/consultaasistentes` |
| Para probar en desarrollo | `https://test-devx.sii.cl/test/transversal/consultaasistentes-ms` |

---

## Trazabilidad Extra (Extensión)

Para agregar información adicional a la trazabilidad automática:

### 1. Obtener el ID de trazabilidad en el endpoint

```java
@GetMapping(path = "/{rutdv}/operacion")
public ResponseEntity<?> operacion(
    @PathVariable String rutdv,
    @RequestHeader(value = "X-SII-REQUEST-TRACE-ID", defaultValue = "") String traceId
) {
    // Registrar extensión de trazabilidad
    log.info(buildTraceExtension(traceId, rutdv));
    // ...
}
```

### 2. Estructura del JSON a loggear (log.info)

```json
{
  "idTrazabilidad": "UUID obtenido del header X-SII-REQUEST-TRACE-ID",
  "fecha": "DD/MM/YYYY 24HH:MI:SS",
  "trazabilidad": "arsii-extension",
  "extension": {
    "rut": "15340234-5",
    "campo1": "valor1",
    "campo2": "valor2"
  }
}
```

> El campo `"trazabilidad"` **siempre** debe tener el valor `"arsii-extension"`.

### 3. Ejemplo completo

```json
{
  "idTrazabilidad": "2601725c-237e-43a8-bb87-1ea88946810e",
  "fecha": "12/05/2025 11:17:49",
  "trazabilidad": "arsii-extension",
  "extension": {
    "rut": "15340234-5",
    "monto": "777",
    "tipoDocumento": "DTE"
  }
}
```

### 4. Configuración Fluentbit (solicitar a Middleware)

Solicitar agregar este INPUT en Fluentbit (reemplazar `{app}` con el nombre del ms):

```ini
[INPUT]
    Name tail
    Path /var/log/containers/{app}-ms-*.log
    multiline.parser cri
    Tag traza.log
    Mem_Buf_Limit 3MB
    Skip_Long_Lines On
```

Luego solicitar un **rolling-restart** para aplicar los cambios.

---

## URLs de Herramientas ARSII

| Herramienta | URL |
|-------------|-----|
| GitLab Dev | `http://cefio.sii.cl/byd1/byd-dev` |
| GitLab QA | `http://cefio.sii.cl/byd1/byd-qa` |
| GitLab Prod | `http://cefio.sii.cl/byd1/byd-prd` |
| TeamCity | `http://tinquilco01.sii.cl:8111/overview?mode=builds` |
| Monitoreo | `http://monitoring-{ambiente}.sii.cl` |
| Trazabilidad (QA intra) | `https://clintqa.sii.cl/trazabilidad-intra/` |
| Showcase GW (QA intra) | `https://clintqa.sii.cl/showcase-intra/config-gw` |
| ARSII Gen | `https://tinquilco02.sii.cl:11443/arsiigen` |

---

## Headers de Sesión (Resumen)

### Frontend
- `/app/session/status` — verificar sesión activa

### Backend (enviados por el Gateway)
- `X-SII-REQUEST-TRACE-ID` — ID único del request
- `X-SII-SESSION-USER-ID` — RUT autenticado
- `X-SII-SESSION-USER-PROFILES` — perfiles (separados por coma)
- `X-SII-SESSION-USER-REP` — RUT representante
- `X-SII-SESSION-USER-AUTH-TYPE` — tipo de auth (`CT`, `CU`, `CL`, `FN`)
- `X-SII-SESSION-EXPIRES-AT` — expiración de la sesión
