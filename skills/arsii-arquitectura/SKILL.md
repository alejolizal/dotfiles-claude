---
name: arsii-arquitectura
description: "Guía de arquitectura de software ARSII Cloud SII: API First, Richardson Level 2, RFC 9457 Problem Details, SOLID, MapStruct, naming de DTOs, validaciones en capas, evitar if anidados, comentarios y trazabilidad institucional."
---

# Arquitectura de Software ARSII Cloud

Guía de decisiones de diseño para microservicios ARSII Cloud del SII. Define el estándar de cómo escribir código — no solo que funcione, sino que sea claro, mantenible y correcto.

---

## 1. Filosofía de Comentarios

**Regla principal: el código debe explicarse solo. Los comentarios explican el PORQUÉ, nunca el QUÉ.**

### Cuándo NO comentar

```java
// MAL — el código ya lo dice:
// Incrementa el contador
contador++;

// MAL — nombre de método auto-explicativo:
// Calcula el total de declaraciones
int total = calcularTotalDeclaraciones(rut);

// MAL — código comentado (usar git para historia):
// List<Contribuyente> resultado = repositoryViejo.findAll();
```

### Cuándo SÍ comentar

```java
// BIEN — explica una decisión no obvia (el PORQUÉ):
// Oracle no soporta OFFSET/FETCH en versiones < 12c del servidor de QA,
// por eso usamos la paginación con ROWNUM en lugar de Pageable nativo.
String sql = "SELECT * FROM (SELECT t.*, ROWNUM rn FROM (...) WHERE ROWNUM <= :fin) WHERE rn > :inicio";

// BIEN — alerta de efecto secundario o restricción de negocio:
// El RUT debe incluir el dígito verificador. La validación upstream
// ya lo garantiza, pero el servicio externo lo rechaza sin él.
String rutCompleto = rut + "-" + dv;

// BIEN — Javadoc en métodos públicos de interfaces de servicio y controllers
```

### Javadoc: solo en contratos públicos

```java
/**
 * Retorna el resumen tributario de un contribuyente.
 *
 * @param rut RUT con dígito verificador (ej: "12345678-9")
 * @return resumen con declaraciones, deudas y estado
 * @throws ResourceNotFoundException si el RUT no existe en el sistema
 */
ContribuyenteResponseDto findByRut(String rut);
```

> Javadoc va en la **interfaz**, no en la implementación. La implementación no necesita repetirlo.

---

## 2. Naming Conventions

El código se lee mucho más de lo que se escribe. Nombres claros eliminan la necesidad de comentarios.

### Clases y tipos

| Tipo | Convención | Ejemplo |
|------|-----------|---------|
| Clases / interfaces | `PascalCase` | `ContribuyenteService` |
| Records (DTOs) | `PascalCase` | `ContribuyenteResponse` |
| Enums | `PascalCase` | `EstadoContribuyente` |
| Constantes | `UPPER_SNAKE_CASE` | `MAX_REINTENTOS` |
| Paquetes | `lowercase`, sin abreviaciones | `ms.repository.jpa` |

### Métodos — intención clara desde el nombre

| Prefijo | Significado | Ejemplo |
|---------|------------|---------|
| `find*` | Busca, puede retornar vacío/Optional | `findByRut()` |
| `get*` | Obtiene, lanza excepción si no existe | `getContribuyente()` |
| `create*` | Crea y persiste | `createDeclaracion()` |
| `update*` | Actualiza existente | `updateEstado()` |
| `delete*` / `remove*` | Elimina | `deleteById()` |
| `build*` | Construye objeto sin persistir | `buildResponse()` |
| `is*` / `has*` / `can*` | Booleano | `isActivo()`, `hasPermiso()` |
| `calculate*` / `compute*` | Lógica de cálculo | `calculateMonto()` |

### Variables — sin abreviaciones ni genéricos

```java
// MAL — nombres sin significado:
var data   = service.findAll();
var result = mapper.map(obj);
var temp   = calcular(x, y);
Object res = repo.findById(id);

// BIEN — nombres que comunican intención:
List<ContribuyenteResponse> contribuyentes = service.findAll();
ContribuyenteResponse       response       = mapper.toResponse(entity);
BigDecimal                  montoCalculado = calcularMontoDeuda(rut, periodo);
Optional<Contribuyente>     contribuyente  = repository.findByRut(rut);
```

### `record` para DTOs — regla explícita

**Todos los DTOs de request y response deben ser `record`**, no `class`.

```java
// BIEN — record: inmutable, sin setters, sin boilerplate
public record ContribuyenteCreateRequest(
    @NotBlank @Size(max = 12)  String rut,
    @NotBlank @Size(max = 200) String razonSocial,
    @Email    @Size(max = 100) String email
) {}

public record ContribuyenteResponse(
    String              rut,
    String              razonSocial,
    EstadoContribuyente estado,
    LocalDateTime       fechaCreacion
) {}

// MAL — class con Lombok para un DTO (innecesario):
@Data
@NoArgsConstructor
@AllArgsConstructor
public class ContribuyenteDto {
    private String rut;
    private String razonSocial;
    // ... setters expuestos, mutable, más boilerplate
}
```

> `record` = inmutable por diseño. Nadie puede modificar el DTO en tránsito. Perfecto para contratos de API.

---

## 3. API First (Contract-Driven Design)

**El contrato define la implementación, no al revés.**

### Orden de trabajo

```
1. Definir el contrato (OpenAPI con anotaciones @Operation, @ApiResponse)
2. Definir DTOs de request y response
3. Definir la interfaz del service
4. Implementar el service
5. Nunca exponer la entidad JPA directamente
```

### Naming de DTOs

| Caso | Nombre |
|------|--------|
| Crear recurso | `{Recurso}CreateRequest` |
| Actualizar recurso | `{Recurso}UpdateRequest` |
| Filtros de búsqueda | `{Recurso}SearchRequest` |
| Respuesta individual | `{Recurso}Response` |
| Respuesta paginada | `{Recurso}PageResponse` |
| Respuesta resumida (listados) | `{Recurso}SummaryResponse` |
| Error (RFC 9457) | `ProblemDetail` (Spring Boot nativo) |

```java
// BIEN — DTO separados por intención
record ContribuyenteCreateRequest(
    @NotBlank @Size(max = 12) String rut,
    @NotBlank @Size(max = 200) String razonSocial,
    @Email @Size(max = 100)   String email
) {}

record ContribuyenteResponse(
    String rut,
    String razonSocial,
    String email,
    EstadoContribuyente estado,
    LocalDateTime fechaCreacion
) {}

// MAL — DTO único para todo (mezcla creación y respuesta)
class ContribuyenteDto { ... }
```

---

## 3. Richardson Maturity Model — Objetivo: Level 2

| Level | Descripción | Ejemplo |
|-------|-------------|---------|
| 0 | Un endpoint, todo POST | `POST /api` con acción en body |
| 1 | Recursos en URL | `POST /contribuyentes` pero sin verbos correctos |
| **2** | **Recursos + Verbos HTTP + Status Codes correctos** | **Objetivo ARSII** |
| 3 | HATEOAS (links en respuesta) | Opcional, no requerido |

### Level 2 en práctica

```
GET    /{rut}-{dv}/recurso/v1/contribuyentes        → 200 OK / 404 Not Found
POST   /{rut}-{dv}/recurso/v1/contribuyentes        → 201 Created (con Location header)
PUT    /{rut}-{dv}/recurso/v1/contribuyentes        → 200 OK / 404 Not Found
PATCH  /{rut}-{dv}/recurso/v1/contribuyentes/estado → 200 OK
DELETE /{rut}-{dv}/recurso/v1/contribuyentes        → 204 No Content
```

### Códigos HTTP correctos

| Situación | Código |
|-----------|--------|
| Éxito con cuerpo | `200 OK` |
| Creación exitosa | `201 Created` + header `Location` |
| Éxito sin cuerpo | `204 No Content` |
| Request inválido / validación | `400 Bad Request` |
| No autenticado | `401 Unauthorized` |
| Sin permisos | `403 Forbidden` |
| Recurso no encontrado | `404 Not Found` |
| Conflicto (duplicado) | `409 Conflict` |
| Error interno | `500 Internal Server Error` |

> **Nunca** retornar 200 con `{ "error": true }` en el body. El status HTTP comunica el resultado.

---

## 4. Manejo de Errores — RFC 9457 (Problem Details)

Spring Boot 3 implementa RFC 9457 de forma nativa con `ProblemDetail`.

### Estructura estándar

```json
{
  "type":     "https://api.sii.cl/errors/contribuyente-no-encontrado",
  "title":    "Contribuyente no encontrado",
  "status":   404,
  "detail":   "No existe el RUT 12345678-9 en el sistema",
  "instance": "/12345678-9/recurso/v1/contribuyentes",
  "traceId":  "2601725c-237e-43a8-bb87-1ea88946810e"
}
```

### Jerarquía de excepciones de negocio

```java
// Excepción base (solo para captura en el handler)
public abstract class BusinessException extends RuntimeException {
    protected BusinessException(String message) { super(message); }
}

// Excepciones concretas con significado de negocio
public class ResourceNotFoundException extends BusinessException {
    public ResourceNotFoundException(String entity, Object id) {
        super(entity + " no encontrado con id: " + id);
    }
}

public class ConflictException extends BusinessException {
    public ConflictException(String message) { super(message); }
}

public class BusinessRuleException extends BusinessException {
    public BusinessRuleException(String message) { super(message); }
}
```

> El `GlobalExceptionHandler` captura estas excepciones y las convierte a `ProblemDetail`.
> Ver template en `resources/GlobalExceptionHandler.java.tpl`.

---

## 5. Principios SOLID en Spring Boot

### S — Responsabilidad Única

Cada clase tiene **una razón para cambiar**:

```java
// MAL — controller que hace lógica de negocio y persiste:
@GetMapping("/{rut}")
public ResponseEntity<?> get(@PathVariable String rut) {
    Contribuyente c = repository.findById(rut).orElseThrow(...);
    if (c.getEstado() == INACTIVO) c.setEstado(ACTIVO); // lógica de negocio
    repository.save(c);
    return ResponseEntity.ok(mapper.toResponse(c));
}

// BIEN — controller delgado, lógica en service:
@GetMapping("/{rut}")
public ResponseEntity<ContribuyenteResponse> get(@PathVariable String rut) {
    return ResponseEntity.ok(contribuyenteService.findByRut(rut));
}
```

### L — Sustitución de Liskov

Una subclase debe poder reemplazar a su clase/interfaz base sin romper el comportamiento esperado. En Spring Boot: **una implementación debe cumplir completamente el contrato de su interfaz**, sin sorpresas.

```java
// MAL — la implementación viola el contrato (lanza algo inesperado):
public interface NotificacionService {
    void enviar(String destinatario, String mensaje);
}

@Service
public class NotificacionEmailService implements NotificacionService {
    public void enviar(String destinatario, String mensaje) {
        if (destinatario == null)
            throw new NullPointerException(); // no documentado en la interfaz
    }
}

// BIEN — la implementación respeta el contrato documentado:
public interface NotificacionService {
    /**
     * @throws BusinessRuleException si el destinatario es inválido
     */
    void enviar(String destinatario, String mensaje);
}

@Service
public class NotificacionEmailService implements NotificacionService {
    public void enviar(String destinatario, String mensaje) {
        if (!StringUtils.hasText(destinatario))
            throw new BusinessRuleException("Destinatario requerido");
        // ...
    }
}
```

> El contrato de la interfaz (Javadoc + excepciones declaradas) es una promesa. La implementación no puede romperla ni ampliarla silenciosamente.

### O — Abierto/Cerrado

Extender comportamiento sin modificar código existente.
Usar Strategy o polimorfismo en lugar de if/switch por tipo:

```java
// MAL — agregar tipo obliga a modificar el método:
public BigDecimal calcularImpuesto(String tipo, BigDecimal base) {
    if (tipo.equals("IVA"))  return base.multiply(BigDecimal.valueOf(0.19));
    if (tipo.equals("BOLETA")) return base.multiply(BigDecimal.valueOf(0.10));
    throw new IllegalArgumentException("Tipo desconocido");
}

// BIEN — cada tipo sabe calcularse:
public interface CalculadorImpuesto {
    BigDecimal calcular(BigDecimal base);
}

@Component("IVA")
public class CalculadorIva implements CalculadorImpuesto {
    public BigDecimal calcular(BigDecimal base) {
        return base.multiply(BigDecimal.valueOf(0.19));
    }
}
```

### I — Segregación de Interfaces

Interfaces pequeñas y cohesivas. No forzar implementaciones vacías:

```java
// MAL — interface fat:
public interface ContribuyenteService {
    ContribuyenteResponse findByRut(String rut);
    void crear(ContribuyenteCreateRequest req);
    List<ReporteDto> generarReporteMensual();       // ¿qué hace esto aquí?
    void enviarNotificacion(String rut, String msg); // responsabilidad distinta
}

// BIEN — interfaces por responsabilidad:
public interface ContribuyenteQueryService {
    ContribuyenteResponse findByRut(String rut);
    Page<ContribuyenteResponse> buscar(ContribuyenteSearchRequest req, Pageable pageable);
}

public interface ContribuyenteCommandService {
    ContribuyenteResponse crear(ContribuyenteCreateRequest req);
    ContribuyenteResponse actualizar(String rut, ContribuyenteUpdateRequest req);
}
```

### D — Inversión de Dependencias

Depender de abstracciones (interfaces), no de implementaciones concretas:

```java
// MAL — depende de la implementación:
@Service
public class PagoService {
    private final PagoServiceImpl pagoServiceImpl;  // dependencia concreta
}

// BIEN — depende de la interfaz:
@Service
@RequiredArgsConstructor
public class DeclaracionServiceImpl implements DeclaracionService {
    private final ContribuyenteQueryService contribuyenteService; // interfaz
    private final DeclaracionRepository repository;              // interfaz JPA
    private final DeclaracionMapper mapper;                      // interfaz MapStruct
}
```

---

## 6. Interfaces: cuándo sí y cuándo no

### Siempre definir interfaz para

- **Services**: el contrato define qué hace el componente, independiente de cómo
- **Mappers**: MapStruct genera la implementación

### No crear interfaz para

- Repositorios (`JpaRepository` ya es interfaz)
- Clases de configuración (`@Configuration`)
- Clases utilitarias estáticas
- Implementaciones únicas que **nunca** serán intercambiadas

```java
// No necesita interfaz (utilitaria estática):
public final class RutValidator {
    private RutValidator() {}
    public static boolean esValido(String rut) { ... }
}

// Sí necesita interfaz (servicio de negocio):
public interface ContribuyenteService { ... }

@Service
public class ContribuyenteServiceImpl implements ContribuyenteService { ... }
```

---

## 7. Validaciones — Una sola vez, en el lugar correcto

### Dónde validar qué

| Tipo | Dónde | Cómo |
|------|-------|------|
| Formato / estructura | Controller | `@Valid` + `@NotBlank`, `@Size`, `@Email` en DTO |
| Reglas de negocio | Service | Lanzar `BusinessRuleException` o `ConflictException` |
| Integridad de datos | BD | Constraints Oracle (NOT NULL, UNIQUE, FK) |

### Nunca validar lo mismo dos veces

```java
// MAL — validar formato en service (ya lo hace @Valid en controller):
public ContribuyenteResponse crear(ContribuyenteCreateRequest req) {
    if (req.getRut() == null || req.getRut().isBlank()) // REDUNDANTE
        throw new IllegalArgumentException("RUT requerido");
    ...
}

// BIEN — el DTO valida formato, el service valida regla de negocio:
public ContribuyenteResponse crear(ContribuyenteCreateRequest req) {
    if (repository.existsByRut(req.getRut()))
        throw new ConflictException("RUT ya registrado: " + req.getRut());
    ...
}
```

---

## 8. Evitar if Anidados — Guard Clauses y Polimorfismo

### Guard Clauses (retorno temprano)

```java
// MAL — flecha de if anidados:
public ContribuyenteResponse procesar(String rut) {
    if (rut != null) {
        if (!rut.isBlank()) {
            Optional<Contribuyente> opt = repository.findById(rut);
            if (opt.isPresent()) {
                Contribuyente c = opt.get();
                if (c.getEstado() == ACTIVO) {
                    return mapper.toResponse(c);
                }
            }
        }
    }
    return null;
}

// BIEN — guard clauses + Optional:
public ContribuyenteResponse procesar(String rut) {
    Contribuyente contribuyente = repository.findById(rut)
        .orElseThrow(() -> new ResourceNotFoundException("Contribuyente", rut));

    if (contribuyente.getEstado() != ACTIVO)
        throw new BusinessRuleException("El contribuyente no está activo");

    return mapper.toResponse(contribuyente);
}
```

### Optional en lugar de null checks

```java
// MAL:
Contribuyente c = repository.findById(rut);
if (c != null) { ... }

// BIEN:
repository.findById(rut)
    .map(mapper::toResponse)
    .orElseThrow(() -> new ResourceNotFoundException("Contribuyente", rut));
```

### Enums con comportamiento (evitar switch por tipo)

```java
// MAL — switch que crece con cada nuevo estado:
public String obtenerMensaje(EstadoContribuyente estado) {
    return switch (estado) {
        case ACTIVO   -> "Contribuyente habilitado";
        case INACTIVO -> "Contribuyente deshabilitado";
        case BLOQUEADO -> "Acceso bloqueado";
    };
}

// BIEN — el enum sabe su propio mensaje:
public enum EstadoContribuyente {
    ACTIVO("Contribuyente habilitado"),
    INACTIVO("Contribuyente deshabilitado"),
    BLOQUEADO("Acceso bloqueado");

    private final String mensaje;
    EstadoContribuyente(String mensaje) { this.mensaje = mensaje; }
    public String getMensaje() { return mensaje; }
}
```

---

## 9. Mappers con MapStruct

**Regla:** nunca mapear manualmente en service o controller. Siempre MapStruct.

```java
@Mapper(componentModel = "spring")
public interface ContribuyenteMapper {

    ContribuyenteResponse toResponse(Contribuyente entity);

    @Mapping(target = "id",            ignore = true)
    @Mapping(target = "version",       ignore = true)
    @Mapping(target = "fechaCreacion", ignore = true)
    @Mapping(target = "fechaUpdate",   ignore = true)
    @Mapping(target = "estado",        constant = "ACTIVO")
    Contribuyente toEntity(ContribuyenteCreateRequest request);

    // Mapeo de lista (MapStruct lo genera automáticamente)
    List<ContribuyenteResponse> toResponseList(List<Contribuyente> entities);

    // Actualización parcial sobre entidad existente
    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    void updateFromRequest(ContribuyenteUpdateRequest request,
                           @MappingTarget Contribuyente entity);
}
```

> `componentModel = "spring"` permite inyectar el mapper con `@Autowired` / constructor.

---

## 10. Trazabilidad Institucional ARSII

Todo endpoint que procese datos de un contribuyente **debe** loggear la extensión de trazabilidad.

### Implementación en controller

```java
@GetMapping
public ResponseEntity<ContribuyenteResponse> get(
        @PathVariable String rut,
        @PathVariable String dv,
        @RequestHeader(value = "X-SII-REQUEST-TRACE-ID",      defaultValue = "") String traceId,
        @RequestHeader(value = "X-SII-SESSION-USER-ID",       defaultValue = "") String userId,
        @RequestHeader(value = "X-SII-SESSION-USER-PROFILES", defaultValue = "") String profiles
) {
    logTraza(traceId, rut, dv);
    return ResponseEntity.ok(contribuyenteService.findByRut(rut + "-" + dv));
}

private void logTraza(String traceId, String rut, String dv) {
    String fecha = LocalDateTime.now()
        .format(DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss"));
    log.info("""
        {"idTrazabilidad":"%s","fecha":"%s","trazabilidad":"arsii-extension",\
        "extension":{"rut":"%s-%s"}}
        """.formatted(traceId, fecha, rut, dv).strip());
}
```

> El campo `"trazabilidad"` **siempre** es `"arsii-extension"`. El `log.info()` es obligatorio.

---

## 11. Circuit Breaker con Resilience4j (Feign)

Cuando un microservicio llama a otro vía Feign, el servicio remoto puede fallar o tardar demasiado. Sin Circuit Breaker, un ms caído puede **encadenar fallas** a todos los que lo llaman (cascading failure).

### Estados del Circuit Breaker

```
          fallas > umbral              prueba exitosa
CLOSED ──────────────────► OPEN ──────────────────► HALF_OPEN
  ▲                                                      │
  └──────────────────── falla en prueba ─────────────────┘
                         vuelve a OPEN

CLOSED    → opera normal, cuenta fallas
OPEN      → rechaza llamadas inmediatamente (fallback), sin llamar al ms
HALF_OPEN → deja pasar una llamada de prueba para ver si el ms se recuperó
```

> **Por qué importa:** si el ms-externo tarda 30 segundos en timeout, y tu ms recibe 100 req/seg, en segundos tienes 3000 threads colgados. El Circuit Breaker corta el circuito y responde con fallback en milisegundos.

### Dependencia

```xml
<dependency>
    <groupId>io.github.resilience4j</groupId>
    <artifactId>resilience4j-spring-boot3</artifactId>
</dependency>
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-aop</artifactId>
</dependency>
```

### Configuración en application.properties

```properties
# ─── Circuit Breaker ──────────────────────────────────────────────────
# Nombre del CB: debe coincidir con el usado en @CircuitBreaker(name = "...")

resilience4j.circuitbreaker.instances.msContribuyentes.sliding-window-size=10
resilience4j.circuitbreaker.instances.msContribuyentes.failure-rate-threshold=50
resilience4j.circuitbreaker.instances.msContribuyentes.wait-duration-in-open-state=10s
resilience4j.circuitbreaker.instances.msContribuyentes.permitted-number-of-calls-in-half-open-state=3
resilience4j.circuitbreaker.instances.msContribuyentes.slow-call-duration-threshold=2s
resilience4j.circuitbreaker.instances.msContribuyentes.slow-call-rate-threshold=50

# ─── Timeout (evitar threads colgados) ────────────────────────────────
resilience4j.timelimiter.instances.msContribuyentes.timeout-duration=3s

# ─── Feign timeout base ────────────────────────────────────────────────
feign.client.config.default.connect-timeout=2000
feign.client.config.default.read-timeout=5000
```

### Implementación en el Service (patrón recomendado)

El Circuit Breaker va en el **service**, no en el Feign client ni en el controller. Así la lógica de fallback está en el lugar correcto: la capa de negocio.

```java
@Service
@RequiredArgsConstructor
public class DeclaracionServiceImpl implements DeclaracionService {

    private final ContribuyenteClient contribuyenteClient; // Feign

    /**
     * Llama al ms-contribuyentes con Circuit Breaker.
     * Si el ms falla o está OPEN → ejecuta el fallback.
     */
    @CircuitBreaker(name = "msContribuyentes", fallbackMethod = "contribuyenteFallback")
    @TimeLimiter(name = "msContribuyentes")
    public ContribuyenteResponse obtenerContribuyente(String rut) {
        return contribuyenteClient.findByRut(rut);
    }

    /**
     * Fallback: qué hacer cuando el ms-contribuyentes no responde.
     *
     * OPCIONES según el caso de negocio:
     *  A) Lanzar excepción controlada (503 Service Unavailable)
     *  B) Retornar datos desde caché local
     *  C) Retornar respuesta degradada (datos parciales)
     */
    private ContribuyenteResponse contribuyenteFallback(String rut, Throwable causa) {
        // Opción A — lanzar excepción con mensaje claro (más común en ARSII)
        throw new ServiceUnavailableException(
            "El servicio de contribuyentes no está disponible. Reintente más tarde."
        );

        // Opción B — retornar desde caché (si se implementa)
        // return cacheService.getContribuyente(rut)
        //     .orElseThrow(() -> new ServiceUnavailableException("..."));

        // Opción C — respuesta degradada (solo si el negocio lo permite)
        // return ContribuyenteResponse.degradado(rut);
    }
}
```

### Excepción para servicios no disponibles

```java
public class ServiceUnavailableException extends BusinessException {
    public ServiceUnavailableException(String message) { super(message); }
}
```

Agregar al `GlobalExceptionHandler`:

```java
@ExceptionHandler(ServiceUnavailableException.class)
public ProblemDetail handleServiceUnavailable(ServiceUnavailableException ex,
                                               WebRequest request) {
    ProblemDetail problem = ProblemDetail.forStatusAndDetail(
        HttpStatus.SERVICE_UNAVAILABLE, ex.getMessage()
    );
    problem.setType(URI.create(BASE_TYPE + "servicio-no-disponible"));
    problem.setTitle("Servicio externo no disponible");
    problem.setProperty("timestamp", Instant.now());
    return problem;
}
```

### Cuándo aplicar Circuit Breaker

| Situación | Aplicar CB |
|-----------|-----------|
| Llamada a otro ms vía Feign | **Sí, siempre** |
| Llamada a API externa (SII, terceros) | **Sí, siempre** |
| Consulta a base de datos propia | No (HikariCP ya maneja timeouts de pool) |
| Llamada entre capas internas del mismo ms | No |

> **Regla ARSII:** todo `@FeignClient` debe tener un `@CircuitBreaker` correspondiente en el service que lo usa.

---

## 12. @RestControllerAdvice — Interceptor Global de Errores

`@RestControllerAdvice` funciona como un **interceptor global**: se queda escuchando si algún controller lanza una excepción y la transforma en una respuesta HTTP formateada antes de que llegue al cliente.

### Cómo funciona el flujo

```
Request
  │
  ▼
[Controller]  ──lanza excepción──►  [@RestControllerAdvice]
                                           │
                                    captura por tipo
                                           │
                                    construye ProblemDetail
                                           │
                                           ▼
                                    Response HTTP (400/404/409/500)
                                    con body RFC 9457
```

### Por qué es el único lugar donde capturar excepciones

```java
// MAL — cada controller maneja sus propios errores (duplicación, inconsistencia):
@GetMapping("/{rut}")
public ResponseEntity<?> get(@PathVariable String rut) {
    try {
        return ResponseEntity.ok(service.findByRut(rut));
    } catch (ResourceNotFoundException e) {
        return ResponseEntity.status(404).body(Map.of("error", e.getMessage()));
    }
}

// BIEN — el controller confía en que el @RestControllerAdvice lo maneja:
@GetMapping("/{rut}")
public ResponseEntity<ContribuyenteResponse> get(@PathVariable String rut) {
    return ResponseEntity.ok(service.findByRut(rut));  // lanza → ControllerAdvice lo captura
}
```

### Reglas del @RestControllerAdvice

- Un único `GlobalExceptionHandler` por microservicio
- Captura por tipo de excepción (`@ExceptionHandler`)
- Cada excepción de negocio tiene su handler específico con su status HTTP correcto
- El handler genérico (`Exception.class`) es el **último recurso** — si se activa frecuentemente, hay excepciones sin tipar
- El mensaje de error interno **nunca** llega al cliente — solo al log
- El `traceId` del header ARSII se incluye en el `ProblemDetail` para correlacionar con trazabilidad

```java
@RestControllerAdvice
public class GlobalExceptionHandler {

    // Específico primero, genérico al final
    @ExceptionHandler(ResourceNotFoundException.class) // → 404
    @ExceptionHandler(ConflictException.class)         // → 409
    @ExceptionHandler(BusinessRuleException.class)     // → 422
    @ExceptionHandler(MethodArgumentNotValidException.class) // → 400 (@Valid)

    // Último recurso — nunca debe activarse en producción para errores de negocio
    @ExceptionHandler(Exception.class)                 // → 500
}
```

> Ver implementación completa en `resources/GlobalExceptionHandler.java.tpl`.

---

## 13. Anti-patrones Frecuentes

Referencia rápida de lo que **nunca** hacer:

| Anti-patrón | Por qué es malo | Alternativa |
|-------------|----------------|-------------|
| `ResponseEntity<?>` wildcard en return | Rompe el contrato de la API, no documenta qué retorna | `ResponseEntity<ContribuyenteResponse>` |
| `try-catch` en controller para negocio | Duplica lógica, produce respuestas inconsistentes | Dejar que el `@RestControllerAdvice` lo capture |
| Entidad JPA en `@ResponseBody` | Expone estructura interna, rompe encapsulamiento | Siempre mapear a DTO con MapStruct |
| `@Autowired` en campo | Dificulta testing, oculta dependencias | Constructor injection con `@RequiredArgsConstructor` |
| `Optional.get()` sin `isPresent()` | `NoSuchElementException` en runtime | `.orElseThrow()` o `.map()` |
| `new` dentro de un `@Service` | Crea dependencia no inyectable, no testeable | Inyectar via constructor |
| `System.out.println` para debug | No aparece en logs estructurados, no filtrable | `log.debug()` / `log.info()` |
| `200 OK` con `{ "error": true }` en body | Rompe semántica HTTP, engaña a clientes | Status HTTP correcto + `ProblemDetail` |
| `catch (Exception e) {}` vacío | Silencia errores, imposible diagnosticar | Siempre loggear o relanzar |
| Variables `data`, `result`, `obj`, `temp` | Sin significado de negocio, fuerza a leer el contexto | Nombre descriptivo del dominio |
| Lógica en constructor | Efectos secundarios inesperados, difícil de testear | Usar `@PostConstruct` o factory method |
| `FetchType.EAGER` en relaciones JPA | Carga datos innecesarios, N+1 queries ocultos | Siempre `FetchType.LAZY` |

---

## 14. Checklist de Arquitectura

Antes de hacer PR, verificar:

### Contrato API
- [ ] Endpoints siguen patrón ARSII: `{rut}-{dv}/recurso/v1/{recurso}`
- [ ] Verbos HTTP correctos (GET, POST, PUT, PATCH, DELETE)
- [ ] Status codes correctos (201 en creación, 204 en delete, etc.)
- [ ] DTOs separados: `*Request` / `*Response` — nunca exponer entidad
- [ ] `@Operation` y `@ApiResponse` en controller (OpenAPI)

### Código
- [ ] Controller delgado: sin lógica de negocio, sin try-catch de negocio
- [ ] Service con interfaz + implementación separadas
- [ ] `@Transactional(readOnly = true)` en lecturas
- [ ] Validaciones con `@Valid` en controller — sin repetir en service
- [ ] Sin concatenación de strings en SQL (usar `:parametro`)
- [ ] Sin `FetchType.EAGER` en relaciones JPA
- [ ] Mapper MapStruct — sin mapeo manual
- [ ] Guard clauses: sin if anidados
- [ ] Comentarios solo donde explican el PORQUÉ

### Resiliencia (Feign)
- [ ] Todo `@FeignClient` tiene `@CircuitBreaker` en el service que lo usa
- [ ] Fallback con `ServiceUnavailableException` → 503 en el `GlobalExceptionHandler`
- [ ] Timeout configurado en `application.properties` (`feign.client.config` + `resilience4j.timelimiter`)

### Errores
- [ ] `GlobalExceptionHandler` con `ProblemDetail` (RFC 9457)
- [ ] Excepciones de negocio con nombre descriptivo
- [ ] `ServiceUnavailableException` handler retorna 503
- [ ] Nunca 200 OK con error en body
- [ ] Nunca 500 para errores de negocio controlados

### Trazabilidad
- [ ] Header `X-SII-REQUEST-TRACE-ID` recibido en controller
- [ ] `log.info()` con JSON `"arsii-extension"` en endpoints sensibles

---

## Recursos Disponibles

- `resources/GlobalExceptionHandler.java.tpl` — RFC 9457 completo con ProblemDetail
- `resources/ServicePattern.java.tpl` — Interfaz + Impl con transacciones correctas
- `resources/ApiFirstController.java.tpl` — Controller Level 2 + OpenAPI + trazabilidad
