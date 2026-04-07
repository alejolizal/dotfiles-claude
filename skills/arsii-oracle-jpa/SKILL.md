---
name: arsii-oracle-jpa
description: "Patrones Oracle + JPA para microservicios ARSII Cloud SII con buenas prácticas: entidades limpias, repositorios por nivel de complejidad, Specification para filtros dinámicos y JdbcTemplate para queries complejas."
---

# Oracle + JPA — ARSII Cloud (Buenas Prácticas)

Skill para integrar Oracle con Spring Data JPA en microservicios ARSII Cloud del SII. El principio guía es **usar la herramienta adecuada para cada nivel de complejidad** — sin forzar JPA donde agrega fricción.

---

## Stack de Versiones

| Componente | Versión |
|-----------|---------|
| Java | **17** |
| Spring Boot | **3.1.3** |
| ojdbc | **ojdbc11** (Boot 3.x) |
| Hibernate Dialect | `OracleDialect` (Boot 3.x) |
| HikariCP | incluido en Spring Boot |
| MapStruct | 1.5.5.Final |

---

## Estrategia de Queries por Complejidad

```
SIMPLE   ──► Derived queries (findBy*)
           ──► @Query JPQL
DINÁMICO  ──► Specification + JpaSpecificationExecutor
ORACLE    ──► @Query nativeQuery=true + Proyección de interfaz
COMPLEJO  ──► NamedParameterJdbcTemplate  ← cuando JPA agrega fricción
```

> **Regla:** Si una query necesita más de 3 JOINs, funciones Oracle específicas
> (DECODE, analíticas, jerarquías) o lógica de reporte → usar `NamedParameterJdbcTemplate`.
> JPA es para CRUD y queries de negocio simples/moderadas, no para reportes.

---

## Estructura de Paquetes

```
ms/
├── controller/
├── service/
│   └── impl/
├── repository/
│   ├── jpa/                    ← JpaRepository (CRUD + queries simples/moderadas)
│   │   └── specification/      ← Specification para filtros dinámicos
│   └── jdbc/                   ← NamedParameterJdbcTemplate (queries complejas)
├── entity/                     ← Entidades JPA (@Entity)
├── dto/
│   ├── request/
│   └── response/
├── mapper/                     ← MapStruct: Entity ↔ DTO
├── config/
└── exception/
```

---

## 1. Diseño de Entidades

### Reglas generales

- `@Version` en toda entidad que tenga operaciones de escritura concurrentes
- Relaciones: **siempre `FetchType.LAZY`** — nunca EAGER
- No exponer la entidad fuera del service (usar DTO)
- `ddl-auto=none` **siempre** en ARSII Cloud

```java
@Entity
@Table(name = "CONTRIBUYENTES")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Contribuyente {

    @Id
    @Column(name = "CONT_RUT", nullable = false, length = 12)
    private String rut;

    @NotNull
    @Size(max = 200)
    @Column(name = "CONT_RAZON_SOCIAL", nullable = false, length = 200)
    private String razonSocial;

    @Column(name = "CONT_EMAIL", length = 100)
    private String email;

    @Enumerated(EnumType.STRING)
    @Column(name = "CONT_ESTADO", length = 20)
    private EstadoContribuyente estado;

    @Version
    @Column(name = "CONT_VERSION")
    private Long version;                       // Optimistic locking

    @Column(name = "CONT_FECHA_CREACION", updatable = false)
    private LocalDateTime fechaCreacion;

    @Column(name = "CONT_FECHA_UPDATE")
    private LocalDateTime fechaUpdate;

    @OneToMany(
        mappedBy = "contribuyente",
        cascade  = CascadeType.ALL,
        fetch    = FetchType.LAZY,
        orphanRemoval = true
    )
    private List<Declaracion> declaraciones = new ArrayList<>();

    @PrePersist
    protected void onCreate() {
        this.fechaCreacion = LocalDateTime.now();
        this.fechaUpdate   = LocalDateTime.now();
    }

    @PreUpdate
    protected void onUpdate() {
        this.fechaUpdate = LocalDateTime.now();
    }
}
```

### Entidad de solo lectura (@Immutable + @Subselect)

Cuando se mapea una vista Oracle o una subquery compleja. **Nunca escribir sobre ella.**

```java
@Entity
@Immutable                           // Hibernate no genera UPDATE/DELETE
@Subselect("""
    SELECT
        c.CONT_RUT          AS rut,
        c.CONT_RAZON_SOCIAL AS razonSocial,
        COUNT(d.DECL_ID)    AS totalDeclaraciones,
        MAX(d.DECL_FECHA)   AS ultimaDeclaracion
    FROM CONTRIBUYENTES c
    LEFT JOIN DECLARACIONES d ON d.CONT_RUT = c.CONT_RUT
    GROUP BY c.CONT_RUT, c.CONT_RAZON_SOCIAL
    """)
@Getter
@NoArgsConstructor
public class ResumenContribuyente {

    @Id
    @Column(name = "rut")
    private String rut;

    @Column(name = "razonSocial")
    private String razonSocial;

    @Column(name = "totalDeclaraciones")
    private Long totalDeclaraciones;

    @Column(name = "ultimaDeclaracion")
    private LocalDateTime ultimaDeclaracion;
}
```

---

## 2. Repository JPA — Queries Simples y Moderadas

```java
@Repository
public interface ContribuyenteRepository
        extends JpaRepository<Contribuyente, String>,
                JpaSpecificationExecutor<Contribuyente> {

    // ── Derived query ────────────────────────────────────────────
    Optional<Contribuyente> findByEmail(String email);

    List<Contribuyente> findByEstado(EstadoContribuyente estado);

    boolean existsByRut(String rut);

    // ── JPQL (sobre entidad, no SQL) — para joins moderados ─────
    @Query("""
        SELECT c FROM Contribuyente c
        WHERE c.estado = :estado
          AND c.fechaCreacion >= :desde
        ORDER BY c.fechaCreacion DESC
        """)
    List<Contribuyente> findActivosDesdeFecha(
        @Param("estado") EstadoContribuyente estado,
        @Param("desde")  LocalDateTime desde
    );

    // ── Proyección parcial (no cargar la entidad completa) ───────
    @Query("""
        SELECT c.rut AS rut, c.razonSocial AS razonSocial
        FROM Contribuyente c
        WHERE c.estado = :estado
        """)
    List<ContribuyenteResumenProjection> findResumenByEstado(
        @Param("estado") EstadoContribuyente estado
    );

    // ── Paginación con JPQL ──────────────────────────────────────
    @Query("""
        SELECT c FROM Contribuyente c
        WHERE (:rut IS NULL OR c.rut = :rut)
          AND (:estado IS NULL OR c.estado = :estado)
        """)
    Page<Contribuyente> buscar(
        @Param("rut")    String rut,
        @Param("estado") EstadoContribuyente estado,
        Pageable pageable
    );
}
```

### Proyección de interfaz (solo columnas necesarias)

```java
public interface ContribuyenteResumenProjection {
    String getRut();
    String getRazonSocial();
}
```

---

## 3. Filtros Dinámicos con Specification

Usar cuando los criterios de búsqueda son **opcionales y variables** en runtime.

```java
// ms/repository/jpa/specification/ContribuyenteSpec.java
public final class ContribuyenteSpec {

    private ContribuyenteSpec() {}

    public static Specification<Contribuyente> porRut(String rut) {
        return (root, query, cb) ->
            StringUtils.hasText(rut) ? cb.equal(root.get("rut"), rut) : null;
    }

    public static Specification<Contribuyente> porEstado(EstadoContribuyente estado) {
        return (root, query, cb) ->
            estado != null ? cb.equal(root.get("estado"), estado) : null;
    }

    public static Specification<Contribuyente> creadoDesde(LocalDateTime desde) {
        return (root, query, cb) ->
            desde != null ? cb.greaterThanOrEqualTo(root.get("fechaCreacion"), desde) : null;
    }
}
```

```java
// En el service:
Specification<Contribuyente> spec = Specification
    .where(ContribuyenteSpec.porRut(request.getRut()))
    .and(ContribuyenteSpec.porEstado(request.getEstado()))
    .and(ContribuyenteSpec.creadoDesde(request.getDesde()));

Page<Contribuyente> resultado = repository.findAll(spec, pageable);
```

---

## 4. Queries Complejas con NamedParameterJdbcTemplate

**Cuándo usar:** reportes, agregaciones, múltiples JOINs, funciones Oracle analíticas,
queries que mezclan datos de varias tablas sin relación JPA clara.

```java
// ms/repository/jdbc/ContribuyenteJdbcRepository.java
@Repository
@RequiredArgsConstructor
public class ContribuyenteJdbcRepository {

    private final NamedParameterJdbcTemplate jdbc;

    /**
     * Reporte de contribuyentes con deuda, usando funciones Oracle analíticas.
     * Aquí JPQL sería inadecuado — el SQL Oracle agrega valor real.
     */
    public List<ReporteDeudaDto> reporteDeudaPorRegion(String region, LocalDate desde) {

        String sql = """
            SELECT
                c.CONT_RUT                          AS rut,
                c.CONT_RAZON_SOCIAL                 AS razonSocial,
                SUM(d.DECL_MONTO)                   AS montoTotal,
                COUNT(d.DECL_ID)                     AS cantidadDeclaraciones,
                RANK() OVER (
                    PARTITION BY c.CONT_REGION
                    ORDER BY SUM(d.DECL_MONTO) DESC
                )                                   AS rankingRegion,
                DECODE(
                    SIGN(SYSDATE - MAX(d.DECL_FECHA_VENCIMIENTO)),
                    1,  'VENCIDO',
                    0,  'HOY',
                    -1, 'VIGENTE'
                )                                   AS estadoPlazo
            FROM CONTRIBUYENTES c
            JOIN DECLARACIONES  d ON d.CONT_RUT = c.CONT_RUT
            WHERE c.CONT_REGION = :region
              AND d.DECL_FECHA  >= :desde
            GROUP BY c.CONT_RUT, c.CONT_RAZON_SOCIAL, c.CONT_REGION
            ORDER BY montoTotal DESC
            """;

        MapSqlParameterSource params = new MapSqlParameterSource()
            .addValue("region", region)
            .addValue("desde",  desde);

        return jdbc.query(sql, params, (rs, rowNum) -> ReporteDeudaDto.builder()
            .rut(rs.getString("rut"))
            .razonSocial(rs.getString("razonSocial"))
            .montoTotal(rs.getBigDecimal("montoTotal"))
            .cantidadDeclaraciones(rs.getInt("cantidadDeclaraciones"))
            .rankingRegion(rs.getInt("rankingRegion"))
            .estadoPlazo(rs.getString("estadoPlazo"))
            .build()
        );
    }

    /**
     * Paginación manual con ROWNUM (Oracle 11g/12c compatible).
     */
    public List<ContribuyenteDto> buscarPaginado(String estado, int offset, int limit) {

        String sql = """
            SELECT * FROM (
                SELECT t.*, ROWNUM rn FROM (
                    SELECT CONT_RUT, CONT_RAZON_SOCIAL
                    FROM CONTRIBUYENTES
                    WHERE CONT_ESTADO = :estado
                    ORDER BY CONT_FECHA_CREACION DESC
                ) t WHERE ROWNUM <= :fin
            ) WHERE rn > :inicio
            """;

        MapSqlParameterSource params = new MapSqlParameterSource()
            .addValue("estado", estado)
            .addValue("inicio", offset)
            .addValue("fin",    offset + limit);

        return jdbc.query(sql, params, (rs, rowNum) -> ContribuyenteDto.builder()
            .rut(rs.getString("CONT_RUT"))
            .razonSocial(rs.getString("CONT_RAZON_SOCIAL"))
            .build()
        );
    }
}
```

> **Seguridad:** Siempre usar `:parametro` — **nunca concatenar strings en el SQL**.

---

## 5. Service — Transacciones

```java
@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)     // Default: solo lectura (más eficiente)
public class ContribuyenteServiceImpl implements ContribuyenteService {

    private final ContribuyenteRepository repository;
    private final ContribuyenteJdbcRepository jdbcRepository;
    private final ContribuyenteMapper mapper;

    @Override
    public ContribuyenteResponseDto findByRut(String rut) {
        Contribuyente entity = repository.findById(rut)
            .orElseThrow(() -> new EntityNotFoundException(
                "Contribuyente no encontrado: " + rut));
        return mapper.toResponse(entity);
    }

    @Override
    @Transactional                  // Sobrescribe a readOnly=false para escrituras
    public ContribuyenteResponseDto crear(ContribuyenteRequestDto request) {
        if (repository.existsByRut(request.getRut())) {
            throw new ConflictException("RUT ya registrado: " + request.getRut());
        }
        Contribuyente entity = mapper.toEntity(request);
        return mapper.toResponse(repository.save(entity));
    }

    @Override
    public List<ReporteDeudaDto> reporteDeuda(String region, LocalDate desde) {
        return jdbcRepository.reporteDeudaPorRegion(region, desde);
    }
}
```

---

## 6. application.properties Oracle

```properties
# ─── Oracle DataSource ────────────────────────────────────
spring.datasource.url=jdbc:oracle:thin:@{host}:{port}/{service}
spring.datasource.username=${DB_USER}
spring.datasource.password=${DB_PASS}
spring.datasource.driver-class-name=oracle.jdbc.OracleDriver

# ─── HikariCP ─────────────────────────────────────────────
spring.datasource.hikari.pool-name={app}Pool
spring.datasource.hikari.minimum-idle=5
spring.datasource.hikari.maximum-pool-size=10
spring.datasource.hikari.idle-timeout=300000
spring.datasource.hikari.max-lifetime=600000
spring.datasource.hikari.connection-timeout=30000

# ─── JPA / Hibernate ──────────────────────────────────────
spring.jpa.hibernate.ddl-auto=none
spring.jpa.show-sql=false
spring.jpa.properties.hibernate.dialect=org.hibernate.dialect.OracleDialect
spring.jpa.properties.hibernate.jdbc.batch_size=20
spring.jpa.properties.hibernate.order_inserts=true
spring.jpa.properties.hibernate.order_updates=true

# ─── Logging SQL (solo en desarrollo) ────────────────────
# logging.level.org.hibernate.SQL=DEBUG
# logging.level.org.hibernate.type.descriptor.sql=TRACE
```

---

## Resumen de Decisiones

| Situación | Solución |
|-----------|----------|
| Buscar por campo exacto | Derived query |
| Filtros opcionales en runtime | `Specification` |
| Join de 2-3 tablas con lógica JPA | `@Query` JPQL |
| SQL Oracle (DECODE, analíticas, jerarquías) | `@Query nativeQuery` + proyección |
| Reporte con agregaciones complejas | `NamedParameterJdbcTemplate` |
| Vista Oracle o subquery de solo lectura | `@Subselect` + `@Immutable` |
| Dos esquemas Oracle distintos | `PersistenceConfiguration` multi-datasource |
| Concurrencia en escritura | `@Version` (optimistic locking) |

---

## Recursos Disponibles

- `resources/Entity.java.tpl` — Entidad con buenas prácticas completas
- `resources/Repository.java.tpl` — JpaRepository con todos los patrones
- `resources/JdbcRepository.java.tpl` — NamedParameterJdbcTemplate para queries complejas
- `resources/Specification.java.tpl` — Filtros dinámicos type-safe
- `resources/application-oracle.properties.tpl` — Propiedades Oracle + HikariCP
