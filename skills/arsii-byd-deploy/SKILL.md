---
name: arsii-byd-deploy
description: >
  Guía completa de integración y despliegue con ByD (GitLab + TeamCity) para aplicaciones ARSII Cloud del SII.
  Usa este skill cuando el usuario pregunte sobre: cómo integrar una app a ByD, estructura de repositorios GitLab,
  nomenclatura de proyectos y componentes (ms, ui, batch, lib), cómo hacer build/deploy en TeamCity,
  cómo configurar el Gateway para una nueva app, cómo configurar el Apache (byd-target),
  dónde va el application.properties de ambiente, tests E2E con Cypress, escaneo con Checkmarx,
  o cualquier duda sobre el pipeline CI/CD del SII.
---

# ByD — Integración GitLab + TeamCity (ARSII Cloud)

## Taxonomía de Repositorios

```
http://cefio.sii.cl/{dominio}/{repo}.git
```

- **`{dominio}`**: área de negocio (`iva`, `renta`, `catastro`, `transversal`, `bbrr`, `dte`, `internos`)
- **`{repo}`**: nombre único del repositorio en kebab-case

### Estructura de componentes dentro del repo

| Tipo de aplicación | Ubicación | Nombre |
|--------------------|-----------|--------|
| Backend SpringBoot / NodeJS | `/backend/` | `{app}-ms` |
| Backend SpringBoot Batch | `/backend/` | `{app}-batch` |
| Frontend VueJS | `/frontend/` | `{app}-ui` |
| Librería Java | `/lib/` | `{app}-lib` |
| Módulo JavaScript | `/lib/` | `{app}-plugin` |

**Ejemplo**: repo `iva/formulario-f24` contiene:
- `/backend/formulario-f24-ms` → backend Spring Boot
- `/frontend/formulario-f24-ui` → frontend VueJS

---

## Configuración de la Aplicación

### Configuración por defecto (en el repo)
```
http://cefio.sii.cl/{dominio}/{repo}/blob/develop/backend/{app}-ms/src/main/resources/application.properties
```

### Configuración de ambiente (en ByD)
```
http://cefio.sii.cl/byd1/byd-{contexto}/blob/master/{ambiente}/conf/app/{dominio}/{repo}/{app}-ms/application.properties
```

> En el `application.properties` de ByD **solo incluir** lo que cambia por ambiente: conexiones a BD, URLs de servicios externos. Nunca configuraciones de desarrollo local.

---

## Proceso de Integración a ByD (paso a paso)

### Paso 1 — Solicitar integración (desarrollador → Middleware via JIRA)
Incluir:
- Dominio
- URL del repo: `http://cefio.sii.cl/{dominio}/{repo}.git`
- Nombre de la(s) aplicación(es)
- Emails de 2 integradores (al menos uno interno)

### Paso 2 — Middleware: Registrar en `byd.properties`
Editar: `http://cefio.sii.cl/byd1/byd/-/blob/master/conf/app/arq/byd.properties`

```properties
{repo}.ns={dominio}
{repo}.url=http://cefio.sii.cl/{dominio}/{repo}.git
{repo}.branch=develop
{repo}.apps={app}-ms:springboot,{app}-ui:vuejs
{repo}.targets=devx,cerx,prdx

# Si el frontend debe exponerse a internet:
{repo}.{app}-ui.cluster=internet
```

### Paso 3 — Ejecutar scripts de generación
```bash
./gen.sh {ns} {repo} {app}-ui  {target} agl   # GitLab
./gen.sh {ns} {repo} {app}-ui  {target} atc   # TeamCity

./gen.sh {ns} {repo} {app}-ms  {target} agl
./gen.sh {ns} {repo} {app}-ms  {target} atc
```

### Paso 4 — Push y Build en TeamCity
- Push del proyecto `byd` y `byd-dev`
- Build en TeamCity → Deploy automático

---

## Configurar Gateway para la nueva app

Editar el `application.properties` del gateway correspondiente al dominio y ambiente:
```
http://cefio.sii.cl/byd1/byd-dev/blob/master/{target}/conf/app/{ns}/{ns}-gw/sii-gw-ms/application.properties
```

```properties
spring.cloud.gateway.routes[N].id={app}-ms-0
spring.cloud.gateway.routes[N].uri=http://{app}-ms:8080/{app}-ms
spring.cloud.gateway.routes[N].predicates[0]=Path=/app/{app}/**
spring.cloud.gateway.routes[N].filters[0]=StripBasePath=1
spring.cloud.gateway.routes[N].filters[1]=RewritePath=/{app}/, /{app}-ms/
spring.cloud.gateway.routes[N].filters[2].name=Authorization
spring.cloud.gateway.routes[N].filters[2].args[userIdRegex]=/{app}\-ms)/([0-9]+-[0-9kK])/(.*)
spring.cloud.gateway.routes[N].filters[2].args[userIdRegexGroup]=2
spring.cloud.gateway.routes[N].filters[2].args[profiles]=
```

> El índice `[N]` debe ser el siguiente correlativo — no repetir números con otras rutas.

Luego: push `byd-dev` + build-deploy del gateway en TeamCity.

---

## Configurar Apache (byd-target)

Archivo: `http://cefio.sii.cl/byd1/byd-target/blob/master/{target}/conf/target/{ns}/intranet/{ns}.cfg`

```apache
Alias /{app} /var/www/html/intranet/{app}

<Location /{app}>
    RewriteCond %{REQUEST_FILENAME} !-f
    RewriteRule ^ index.html [QSA,L]
</Location>

<Location /app/{app}>
    RequestHeader set "Host" "{ns}-{target}.sii.cl"
    ProxyPass https://{ns}-{target}.sii.cl/app/{app}
    ProxyPassReverse https://{ns}-{target}.sii.cl/app/{app}
</Location>
```

Luego: push `byd-target` + build-deploy en TeamCity con opción **updateApache**.

---

## Tests E2E (Cypress via ByD)

Ver detalles completos en: `references/byd-e2e.md`

**Estructura rápida**:
```
byd-{ctx}-test/{target}/conf/test/{ns}/{name}/
├── cypress/
│   ├── e2e/main/spec.cy.js     ← test principal
│   └── fixtures/data.json      ← datos del test
```

Ejecutar en TeamCity: `https://pomerape010.sii.cl/buildConfiguration/BYD_Test_e2e`  
Parámetros: `ns`, `name`, `target`

---

## Escaneo de Código con Checkmarx

1. Ingresar a TeamCity: `https://pomerape010.sii.cl/`
2. Navegar a: **BYD → dev → _ → ScanCode**
3. Clic en `...` (Run custom Build) → pestaña **Parameters**:
   - `bydapp`: nombre de la aplicación
   - `bydns`: namespace/dominio
   - `bydversion`: hashId de GitLab (o vacío para LATEST)
4. Ver resultados en **Build log → Step 1/1: scan**
5. Acceder al informe en Checkmarx con el link del build log
   - Tenant: `serviciodeimpuestosinternos`
   - Requiere cuenta Checkmarx (solicitar via JIRA a arquitectura si no tienes)

---

## URLs Clave

| Recurso | URL |
|---------|-----|
| GitLab Dev | `http://cefio.sii.cl/byd1/byd-dev` |
| GitLab QA | `http://cefio.sii.cl/byd1/byd-qa` |
| GitLab Prod | `http://cefio.sii.cl/byd1/byd-prd` |
| TeamCity | `http://tinquilco01.sii.cl:8111/overview?mode=builds` |
| TeamCity (favoritos) | `https://pomerape010.sii.cl/favorite/projects?mode=builds` |
| ARSII Gen (generador) | `https://tinquilco02.sii.cl:11443/arsiigen` |
| Monitoreo | `https://tinquilco02.sii.cl:11443/menu` |
| JIRA | `http://jira.sii.cl:8080/` |
