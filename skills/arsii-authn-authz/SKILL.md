---
name: arsii-authn-authz
description: >
  Guía de autenticación (AuthN) y autorización (AuthZ) para aplicaciones ARSII Cloud del SII.
  Usa este skill siempre que el usuario pregunte sobre: cómo proteger un endpoint, cómo leer el RUT autenticado,
  cómo configurar perfiles de acceso en el Gateway, cómo habilitar el App GW local para desarrollo,
  headers de sesión (X-SII-SESSION-*), flujo de login/sesión en frontend, externalAuthzUrl,
  configuraciones públicas sin autenticación, o cualquier pregunta sobre seguridad de servicios en ARSII Cloud.
---

# AuthN y AuthZ en ARSII Cloud

## Concepto Central

- **AuthN** = Autenticación (¿quién eres?)
- **AuthZ** = Autorización (¿qué puedes hacer?) — ocurre después de AuthN

El control de acceso lo realiza un componente externo llamado **App Gateway (App GW)** o **Api Gateway**.  
**Nunca saltarse la validación del App GW** — hacerlo vulnera la seguridad definida para los aplicativos cloud.

---

## Flujo Frontend

1. Usuario accede a app que requiere sesión → redirige a login
2. Login exitoso → sesión válida → regresa a la app
3. El frontend verifica la sesión periódicamente via:
   ```
   /app/session/status?originalUrl=<URL Aplicacion>
   ```
4. Si sesión inválida para contribuyentes:
   - Bifurcación: `/bifurcacion?originalUrl=<URL>`
   - Login: `/app/session/login?originalUrl=<URL>&type=<CT|CU|FN>`
     - `CT` = Clave Tributaria
     - `CU` = Clave Única
     - `CL` = Clave Legacy (solo con TOKEN legacy válido)
     - `FN` = Funcionario

---

## Backend — Taxonomía de URLs

El Gateway autoriza basándose en la URL:
```
/<app-ms>/<rut-dv>/<path>
```

**Regla base**: el `<rut-dv>` en la URL debe coincidir con el RUT autenticado.  
Por esto, **siempre extraer el RUT de esa posición**, nunca de otra fuente.

---

## Headers que envía el Gateway al Backend

| Header | Descripción |
|--------|-------------|
| `X-SII-SESSION-USER-ID` | RUT del autenticado (independiente de la URL) |
| `X-SII-SESSION-USER-PROFILES` | Perfiles del usuario (separados por coma) |
| `X-SII-SESSION-USER-REP` | RUT representante |
| `X-SII-SESSION-USER-AUTH-TYPE` | `CT`, `CU`, `CL` o `FN` |
| `X-SII-SESSION-EXPIRES-AT` | Fecha de expiración de la sesión |
| `X-SII-REQUEST-TRACE-ID` | ID único del request (registrado en trazabilidad) |

### Ejemplo de uso en Java (Spring Boot)

```java
@GetMapping(path = "/{rutdv}/enviar")
public ResponseEntity<?> enviar(
    @PathVariable String rutdv,
    @RequestHeader("X-SII-SESSION-USER-ID") String userId,
    @RequestHeader("X-SII-SESSION-USER-PROFILES") String profiles
) {
    boolean esElMismoRut = rutdv != null && rutdv.equals(userId);
    boolean tienePerfil  = profiles != null && profiles.contains("<perfil>");

    if (esElMismoRut || tienePerfil) {
        // Autorizado: continuar lógica
        return ResponseEntity.ok().build();
    }
    return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
}
```

---

## Casos Especiales — Configuraciones de Gateway

### 1. Endpoint público (sin autenticación)
Solo para **información pública**. Requiere obligatoriamente **Captcha**.
```properties
spring.cloud.gateway.routes[N].id=mi-app-ms-0
spring.cloud.gateway.routes[N].uri=http://mi-app-ms:8080/mi-app-ms
spring.cloud.gateway.routes[N].predicates[0]=Path=/app/mi-app/recurso/v1/endpoint/publico
spring.cloud.gateway.routes[N].filters[0]=StripBasePath=1
spring.cloud.gateway.routes[N].filters[1]=RewritePath=/mi-app/, /mi-app-ms/
# Sin filtro Authorization = público
```
> Indicar operación por operación (no usar wildcards).

### 2. Endpoint autenticado solo con perfil (sin RUT en URL)
Útil para endpoints de parámetros o datos de funcionarios:
```properties
spring.cloud.gateway.routes[N].filters[2].name=Authorization
spring.cloud.gateway.routes[N].filters[2].args[userIdRegex]=/(mi\-app\-ms)/(.*)
spring.cloud.gateway.routes[N].filters[2].args[userIdRegexGroup]=1
spring.cloud.gateway.routes[N].filters[2].args[profiles]=2101
```

### 3. Endpoint estándar con RUT en URL
```properties
spring.cloud.gateway.routes[N].filters[2].name=Authorization
spring.cloud.gateway.routes[N].filters[2].args[userIdRegex]=/(mi\-app\-ms)/([0-9]+-[0-9kK])/(.*)
spring.cloud.gateway.routes[N].filters[2].args[userIdRegexGroup]=2
spring.cloud.gateway.routes[N].filters[2].args[profiles]=
```

### 4. Autorización externa (externalAuthzUrl)
El Gateway hace un HTTP POST a la URL configurada con este body:
```json
{
  "userId": "<RUT Usuario Autenticado>",
  "profiles": ["<Perfil 1>", "<Perfil N>"],
  "userAuthType": "<CT|CU|CL|FN>",
  "path": "<Path>",
  "headers": { "<Key>": "<Value>" },
  "query": { "<Key>": "<Value>" }
}
```
El servicio responde `HTTP 200` si autoriza.

---

## Habilitar App GW Local (Desarrollo)

Para simular el Gateway en localhost:

**1. `pom.xml`**
```xml
<dependency>
    <groupId>sii.gw</groupId>
    <artifactId>sii-gw-lib</artifactId>
    <version>0.0.4</version>
</dependency>
```

**2. `application.properties`**
```properties
sii.gw.local.enabled=true
```

**3. Clase `@Configuration`**
```java
import jakarta.servlet.Filter;
import sii.gw.lib.SiiAppGwFilter;

@Bean
public Filter appGwFilter() {
    return new SiiAppGwFilter();
}
```

---

## Estructura de Ruta del Backend en el Gateway

| Escenario | Ruta interna (backend) | Ruta expuesta (App GW) |
|-----------|------------------------|------------------------|
| Frontend → Backend | `/app-ms/{rut}-{dv}/{operacion}` | `/app/{app}/{rut}-{dv}/{operacion}` |
| Terceros externos | Solicitar a Sistemas Transversales | `/api/{app}/{rut}-{dv}/{operacion}` |

Para exponer a terceros: solicitar al área de **Sistemas Transversales** indicando Dominio y App (sin sufijo `-ms`).
