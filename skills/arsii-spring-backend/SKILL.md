---
name: arsii-spring-backend
description: "Genera microservicios Spring Boot siguiendo los estándares ARSII Cloud del SII: convenciones de paquetes, URL con RUT, headers de Gateway, Feign clients, trazabilidad y configuración de ambientes."
---

# Generador de Backend ARSII Cloud (Spring Boot)

Skill para crear microservicios Spring Boot que siguen los estándares de arquitectura ARSII Cloud del SII. Complementa `spring_boot_backend` con patrones específicos del ecosistema SII.

## Stack de Versiones ARSII Cloud

| Componente | Versión |
|-----------|---------|
| **Java** | **17** |
| **Spring Boot** | **3.1.3** |
| **Spring Cloud** | **2022.0.4** |
| Spring Cloud OpenFeign | 4.0.4 (incluido en Spring Cloud 2022.0.4) |
| SpringDoc OpenAPI | 2.2.0 |
| MapStruct (opcional) | 1.5.5.Final |

> Estas versiones son las validadas para ambientes ARSII Cloud (devx / cerx / prdx). No actualizar sin coordinación con el equipo de Arquitectura.

---

## Parámetros a Solicitar Antes de Generar

Antes de escribir código, **preguntar al usuario**:

1. **Nombre de la app** (`{app}`): nombre en kebab-case, ej. `consulta-contribuyente` → el ms quedará `consulta-contribuyente-ms`
2. **Dominio** (`{dominio}`): ej. `transversal`, `tributario`, `renta`
3. **Recurso principal** (`{recurso}`): ej. `contribuyentes`, `declaraciones`, `pagos`
4. **¿Usa base de datos?**: Si sí → agregar JPA + driver. Si no → solo Feign clients.
5. **Servicios externos a consumir (Feign)**: listar los ms que consultará

---

## Convenciones ARSII Cloud

### Nomenclatura de Paquetes

```
arsii.{dominio}.{appnamesinquiones}.ms
├── controller
├── service
│   └── impl
├── repository          ← Feign clients (NO JPA si no hay BD)
├── dto
├── model / entity      ← Solo si hay BD
├── config
└── exception
```

> `{appnamesinquiones}` = nombre sin guiones ni puntos, todo minúsculas.
> Ej: `consulta-contribuyente-authv3` → `consultacontribuyenteauthv3`

### Nomenclatura de Clases Java — SINGULAR obligatorio

Los nombres de clases **siempre en singular**, independientemente de que el recurso URL sea plural:

| Clase | Correcto | Incorrecto |
|-------|----------|------------|
| Controller | `ContribuyenteController` | ~~`ContribuyentesController`~~ |
| Service (interface) | `ContribuyenteService` | ~~`ContribuyentesService`~~ |
| ServiceImpl | `ContribuyenteServiceImpl` | ~~`ContribuyentesServiceImpl`~~ |
| ResponseDto | `ContribuyenteResponseDto` | ~~`ContribuyentesResponseDto`~~ |
| RequestDto | `ContribuyenteRequestDto` | ~~`ContribuyentesRequestDto`~~ |
| Entity | `Contribuyente` | ~~`Contribuyentes`~~ |
| Repository | `ContribuyenteRepository` | ~~`ContribuyentesRepository`~~ |

> El recurso en la URL (`/v1/contribuyentes`) puede ser plural, pero el nombre de la clase Java es siempre singular.

### Artifact / Group ID Maven

```xml
<groupId>sii.arq</groupId>
<artifactId>{app-name}</artifactId>   <!-- con guiones -->
<version>1.0.0</version>
```

### Context Path y Puerto

```properties
server.servlet.context-path=/{app}-ms
server.port=8080
spring.application.name={app}-ms
```

### URL Pattern de los Endpoints

```
/{rut}-{dv}/recurso/v1/{recurso}
```

Ejemplo: `/15340234-5/recurso/v1/contribuyentes`

### Headers del Gateway (siempre disponibles en el backend)

| Header | Descripción |
|--------|-------------|
| `X-SII-REQUEST-TRACE-ID` | UUID del request (trazabilidad) |
| `X-SII-SESSION-USER-ID` | RUT autenticado del usuario |
| `X-SII-SESSION-USER-PROFILES` | Perfiles separados por coma |
| `X-SII-SESSION-USER-REP` | RUT del representante |
| `X-SII-SESSION-USER-AUTH-TYPE` | Tipo auth: `CT`, `CU`, `CL`, `FN` |
| `X-SII-SESSION-EXPIRES-AT` | Expiración de sesión |

---

## Estructura de Directorios del Proyecto

El microservicio **siempre** se genera dentro de una carpeta `backend/` en el directorio de trabajo:

```
{directorio-trabajo}/
└── backend/
    ├── README.md
    ├── .gitignore
    └── {app-name}-ms/
        ├── pom.xml
        └── src/main/
            ├── java/arsii/{dominio}/{appnamesinquiones}/ms/
            │   ├── Application.java
            │   ├── controller/
            │   ├── service/impl/
            │   ├── repository/
            │   ├── dto/
            │   ├── entity/        ← solo si hay BD
            │   ├── config/
            │   └── exception/
            └── resources/
                └── application.properties
```

El `README.md` debe incluir: nombre del ms, dominio, instrucciones de build (`mvn clean package`) y variables de entorno requeridas.

El `.gitignore` debe incluir las entradas estándar para proyectos Maven/Java (target/, *.class, *.jar, .idea/, *.iml, .env).

---

## Flujo de Generación

- [ ] Leer parámetros del usuario
- [ ] Crear carpeta `backend/` en el directorio de trabajo
- [ ] Generar `backend/README.md` con info del microservicio
- [ ] Generar `backend/.gitignore` estándar Maven/Java
- [ ] Generar `backend/{app-name}-ms/pom.xml` desde template en `resources/`
- [ ] Generar `application.properties` desde template en `resources/`
- [ ] Generar `Application.java` desde template en `resources/`
- [ ] Generar Controller con patrón ARSII (RUT en path + headers) — nombre en **singular**
- [ ] Generar Service interface + Impl — nombre en **singular**
- [ ] Generar Feign client en `repository/` si hay servicios externos
- [ ] Generar DTOs de request/response — nombre en **singular**
- [ ] Incluir patrón de trazabilidad en el controller
- [ ] Generar `GlobalExceptionHandler` (ver skill `spring_boot_backend`)

---

## Patrón de Trazabilidad (log obligatorio)

En cada endpoint que amerite trazabilidad, loggear el siguiente JSON con `log.info()`:

```json
{
  "idTrazabilidad": "{X-SII-REQUEST-TRACE-ID}",
  "fecha": "DD/MM/YYYY 24HH:MI:SS",
  "trazabilidad": "arsii-extension",
  "extension": {
    "rut": "{rut}-{dv}",
    "campo1": "valor1"
  }
}
```

> El campo `"trazabilidad"` **siempre** debe ser `"arsii-extension"`.

---

## Comunicación entre Microservicios (Feign)

- Los Feign clients van en el paquete `ms.repository`
- La anotación en `Application.java` debe apuntar a ese paquete:

```java
@EnableFeignClients(basePackages = "arsii.{dominio}.{appname}.ms.repository")
```

- URL interna entre ms: `http://{otro-ms}-ms:8080/{otro-ms}-ms`

---

## Recursos Disponibles

Consulta las plantillas en `resources/` para:
- `pom.xml.tpl` — dependencias y configuración Maven ARSII
- `Application.java.tpl` — clase principal con anotaciones ARSII
- `application.properties.tpl` — propiedades con convenciones SII
- `Controller.java.tpl` — controlador con patrón RUT + headers Gateway

---

## Notas

- Usa `spring_boot_backend` como complemento para: GlobalExceptionHandler, validaciones Jakarta, OpenAPI/Swagger.
- Para auth/perfiles ver skill `arsii-authn-authz`.
- Para URLs de acceso ver skill `arsii-urls-taxonomia`.
- Para despliegue con ByD ver skill `arsii-byd-deploy`.
