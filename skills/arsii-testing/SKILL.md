---
name: arsii-testing
description: "Guía completa de testing para microservicios ARSII Cloud SII: pirámide de tests, unit tests con Mockito, controller tests con MockMvc y headers ARSII, JPA slice tests, mocking de Feign clients, assertions RFC 9457 ProblemDetail, test data builders y anti-patrones de testing."
---

# Testing de Microservicios ARSII Cloud

Guía completa para escribir tests confiables, rápidos y mantenibles en microservicios Spring Boot del SII. Un test que pasa por las razones equivocadas es más peligroso que no tener test.

---

## La Pirámide de Tests ARSII

```
         ▲
        /E2E\          ← Muy pocos. Smoke tests en devx/cerx.
       /──────\
      / Integr.\       ← Pocos. @SpringBootTest contexto completo.
     /──────────\
    /  Controller \    ← Varios. @WebMvcTest + MockMvc por recurso.
   /──────────────\
  /   Service Unit  \  ← Muchos. @ExtendWith(MockitoExtension.class).
 /──────────────────\
/ Repository (Slice) \ ← Los necesarios. @DataJpaTest por repositorio.
────────────────────────
```

| Tipo | Anotación | Velocidad | Qué prueba |
|------|-----------|-----------|------------|
| Unit (Service) | `@ExtendWith(MockitoExtension.class)` | Muy rápido | Lógica de negocio aislada |
| Slice (Controller) | `@WebMvcTest` | Rápido | HTTP, validaciones, serialización |
| Slice (Repository) | `@DataJpaTest` | Moderado | Queries SQL, Specifications |
| Integración | `@SpringBootTest` | Lento | Flujo completo end-to-end |

> **Regla:** Si un test unitario puede probar lo mismo, no usar `@SpringBootTest`.

---

## Dependencias en pom.xml

```xml
<!-- Incluido por spring-boot-starter-test -->
<!-- JUnit 5, Mockito, AssertJ, MockMvc, JSONPath -->
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-test</artifactId>
    <scope>test</scope>
</dependency>

<!-- H2 para @DataJpaTest (reemplaza Oracle en tests) -->
<dependency>
    <groupId>com.h2database</groupId>
    <artifactId>h2</artifactId>
    <scope>test</scope>
</dependency>
```

---

## Convenciones de Nombres

El nombre del test debe leer como una oración que describe el comportamiento esperado.

```java
// Patrón: deberia_{resultado}_cuando_{condicion}
// o en inglés: should_{result}_when_{condition}

@Test
void deberia_RetornarContribuyente_Cuando_RutExiste() { }

@Test
void deberia_LanzarNotFoundException_Cuando_RutNoExiste() { }

@Test
void deberia_LanzarConflictException_Cuando_RutYaRegistrado() { }

@Test
void deberia_Retornar400_Cuando_RutEsNulo() { }

@Test
void deberia_RetornarPagina_Cuando_FiltrosOpcionales() { }
```

---

## Estructura: Given / When / Then

Todo test sigue la misma estructura. Sin excepciones.

```java
@Test
void deberia_RetornarContribuyente_Cuando_RutExiste() {
    // GIVEN — preparar el escenario
    String rut = "12345678-9";
    Contribuyente entity = ContribuyenteTestBuilder.porDefecto().build();
    given(repository.findByRut(rut)).willReturn(Optional.of(entity));

    // WHEN — ejecutar la acción bajo prueba
    ContribuyenteResponse resultado = service.findByRut(rut);

    // THEN — verificar el resultado
    assertThat(resultado).isNotNull();
    assertThat(resultado.rut()).isEqualTo(rut);
    assertThat(resultado.estado()).isEqualTo(EstadoContribuyente.ACTIVO);
}
```

---

## 1. Tests de Servicio (Unit Tests)

Prueban la **lógica de negocio pura**. Sin Spring context, sin base de datos.

```java
@ExtendWith(MockitoExtension.class)
class ContribuyenteServiceTest {

    @Mock ContribuyenteRepository repository;
    @Mock ContribuyenteMapper     mapper;

    @InjectMocks ContribuyenteServiceImpl service;

    // ── Caso feliz ───────────────────────────────────────────────────────

    @Test
    void deberia_RetornarContribuyente_Cuando_RutExiste() {
        // GIVEN
        String rut = "12345678-9";
        Contribuyente entity   = ContribuyenteTestBuilder.porDefecto().build();
        ContribuyenteResponse response = ContribuyenteResponseBuilder.porDefecto().build();
        given(repository.findByRut(rut)).willReturn(Optional.of(entity));
        given(mapper.toResponse(entity)).willReturn(response);

        // WHEN
        ContribuyenteResponse resultado = service.findByRut(rut);

        // THEN
        assertThat(resultado.rut()).isEqualTo(rut);
        then(repository).should(times(1)).findByRut(rut);
        then(mapper).should(times(1)).toResponse(entity);
    }

    // ── Excepciones de negocio ───────────────────────────────────────────

    @Test
    void deberia_LanzarNotFoundException_Cuando_RutNoExiste() {
        // GIVEN
        String rut = "99999999-9";
        given(repository.findByRut(rut)).willReturn(Optional.empty());

        // WHEN / THEN
        assertThatThrownBy(() -> service.findByRut(rut))
            .isInstanceOf(ResourceNotFoundException.class)
            .hasMessageContaining(rut);

        then(mapper).shouldHaveNoInteractions(); // mapper no debe llamarse
    }

    @Test
    void deberia_LanzarConflictException_Cuando_RutYaRegistrado() {
        // GIVEN
        ContribuyenteCreateRequest request = new ContribuyenteCreateRequest(
            "12345678-9", "Empresa Ejemplo S.A.", "contacto@ejemplo.cl"
        );
        given(repository.existsByRut(request.rut())).willReturn(true);

        // WHEN / THEN
        assertThatThrownBy(() -> service.crear(request))
            .isInstanceOf(ConflictException.class);

        then(repository).should(never()).save(any());
    }

    // ── Tests parametrizados ─────────────────────────────────────────────

    @ParameterizedTest
    @ValueSource(strings = { "", " ", "  " })
    void deberia_LanzarException_Cuando_RazonSocialEsBlanco(String razonSocial) {
        ContribuyenteCreateRequest request = new ContribuyenteCreateRequest(
            "12345678-9", razonSocial, "email@test.cl"
        );
        // La validación @NotBlank en el DTO se prueba en el controller test
        // Aquí probamos si la regla de negocio adicional del service la detecta
        assertThatThrownBy(() -> service.crear(request))
            .isInstanceOf(BusinessRuleException.class);
    }

    @ParameterizedTest
    @EnumSource(value = EstadoContribuyente.class, names = {"INACTIVO", "BLOQUEADO"})
    void deberia_LanzarException_Cuando_EstadoNoPermiteOperacion(EstadoContribuyente estado) {
        // GIVEN
        Contribuyente entity = ContribuyenteTestBuilder.porDefecto()
            .estado(estado)
            .build();
        given(repository.findByRut(any())).willReturn(Optional.of(entity));

        // WHEN / THEN
        assertThatThrownBy(() -> service.operar("12345678-9"))
            .isInstanceOf(BusinessRuleException.class);
    }
}
```

---

## 2. Tests de Controller (Slice Tests con MockMvc)

Prueban la **capa HTTP**: rutas, serialización, validaciones `@Valid`, status codes y headers ARSII.

```java
@WebMvcTest(ContribuyenteController.class)
class ContribuyenteControllerTest {

    @Autowired MockMvc mockMvc;
    @Autowired ObjectMapper objectMapper;

    @MockBean ContribuyenteService service;

    // ── Headers ARSII reutilizables ──────────────────────────────────────

    private static final String TRACE_ID = "2601725c-237e-43a8-bb87-1ea88946810e";
    private static final String USER_ID  = "12345678-9";

    private MockHttpServletRequestBuilder conHeadersArsii(MockHttpServletRequestBuilder req) {
        return req
            .header("X-SII-REQUEST-TRACE-ID",      TRACE_ID)
            .header("X-SII-SESSION-USER-ID",        USER_ID)
            .header("X-SII-SESSION-USER-PROFILES",  "CONTRIB")
            .header("X-SII-SESSION-USER-AUTH-TYPE", "CU");
    }

    // ── GET — caso feliz: 200 OK ─────────────────────────────────────────

    @Test
    void deberia_Retornar200_Cuando_ContribuyenteExiste() throws Exception {
        // GIVEN
        ContribuyenteResponse response = ContribuyenteResponseBuilder.porDefecto().build();
        given(service.findByRut("12345678-9")).willReturn(response);

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                get("/12345678-9/recurso/v1/contribuyentes")
                    .accept(MediaType.APPLICATION_JSON)))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.rut").value("12345678-9"))
            .andExpect(jsonPath("$.estado").value("ACTIVO"))
            .andExpect(jsonPath("$.razonSocial").isNotEmpty());
    }

    // ── GET — 404 Not Found: verifica ProblemDetail RFC 9457 ────────────

    @Test
    void deberia_Retornar404_Cuando_ContribuyenteNoExiste() throws Exception {
        // GIVEN
        given(service.findByRut(any()))
            .willThrow(new ResourceNotFoundException("Contribuyente", "99999999-9"));

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                get("/99999999-9/recurso/v1/contribuyentes")
                    .accept(MediaType.APPLICATION_PROBLEM_JSON)))
            .andExpect(status().isNotFound())
            // Assertions RFC 9457
            .andExpect(jsonPath("$.status").value(404))
            .andExpect(jsonPath("$.title").value("Recurso no encontrado"))
            .andExpect(jsonPath("$.detail").isNotEmpty())
            .andExpect(jsonPath("$.type").isNotEmpty())
            .andExpect(jsonPath("$.instance").isNotEmpty());
    }

    // ── POST — 201 Created con Location header ───────────────────────────

    @Test
    void deberia_Retornar201_Cuando_CreacionExitosa() throws Exception {
        // GIVEN
        ContribuyenteCreateRequest request = new ContribuyenteCreateRequest(
            "12345678-9", "Empresa Ejemplo S.A.", "contacto@ejemplo.cl"
        );
        ContribuyenteResponse response = ContribuyenteResponseBuilder.porDefecto().build();
        given(service.crear(any())).willReturn(response);

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                post("/12345678-9/recurso/v1/contribuyentes")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(objectMapper.writeValueAsString(request))))
            .andExpect(status().isCreated())
            .andExpect(header().exists("Location"))
            .andExpect(jsonPath("$.rut").value("12345678-9"));
    }

    // ── POST — 400 Bad Request: validación @Valid ────────────────────────

    @Test
    void deberia_Retornar400_Cuando_RazonSocialEsNula() throws Exception {
        // GIVEN — request con campo requerido nulo
        String requestInvalido = """
            {
              "rut": "12345678-9",
              "razonSocial": null,
              "email": "ok@test.cl"
            }
            """;

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                post("/12345678-9/recurso/v1/contribuyentes")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(requestInvalido)))
            .andExpect(status().isBadRequest())
            .andExpect(jsonPath("$.status").value(400))
            .andExpect(jsonPath("$.campos.razonSocial").isNotEmpty()); // campo específico

        // El service NO debe ser llamado si el request es inválido
        then(service).shouldHaveNoInteractions();
    }

    // ── POST — 409 Conflict ──────────────────────────────────────────────

    @Test
    void deberia_Retornar409_Cuando_RutDuplicado() throws Exception {
        // GIVEN
        given(service.crear(any())).willThrow(new ConflictException("RUT ya registrado"));

        ContribuyenteCreateRequest request = new ContribuyenteCreateRequest(
            "12345678-9", "Empresa S.A.", "email@test.cl"
        );

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                post("/12345678-9/recurso/v1/contribuyentes")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(objectMapper.writeValueAsString(request))))
            .andExpect(status().isConflict())
            .andExpect(jsonPath("$.status").value(409));
    }

    // ── DELETE — 204 No Content ──────────────────────────────────────────

    @Test
    void deberia_Retornar204_Cuando_EliminacionExitosa() throws Exception {
        willDoNothing().given(service).eliminar(1L);

        mockMvc.perform(conHeadersArsii(
                delete("/12345678-9/recurso/v1/contribuyentes/1")))
            .andExpect(status().isNoContent())
            .andExpect(content().string("")); // sin body
    }
}
```

---

## 3. Tests de Repositorio (JPA Slice Tests)

Prueban **queries, Specifications y comportamiento JPA** contra H2 en memoria.

```java
@DataJpaTest
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.ANY) // usa H2
class ContribuyenteRepositoryTest {

    @Autowired ContribuyenteRepository repository;
    @Autowired TestEntityManager em;

    // ── Setup: insertar datos de prueba ──────────────────────────────────

    private Contribuyente persistir(Contribuyente contribuyente) {
        return em.persistFlushFind(contribuyente); // persist + flush + find (refresca desde BD)
    }

    // ── Derived queries ──────────────────────────────────────────────────

    @Test
    void deberia_EncontrarPorRut_Cuando_Existe() {
        // GIVEN
        persistir(ContribuyenteTestBuilder.porDefecto().rut("12345678-9").build());

        // WHEN
        Optional<Contribuyente> resultado = repository.findByRut("12345678-9");

        // THEN
        assertThat(resultado).isPresent();
        assertThat(resultado.get().getRut()).isEqualTo("12345678-9");
    }

    @Test
    void deberia_RetornarVacio_Cuando_RutNoExiste() {
        Optional<Contribuyente> resultado = repository.findByRut("00000000-0");
        assertThat(resultado).isEmpty();
    }

    // ── Native queries ───────────────────────────────────────────────────

    @Test
    void deberia_PaginarResultados_Cuando_HayMultiplesRegistros() {
        // GIVEN — 5 contribuyentes activos
        IntStream.rangeClosed(1, 5).forEach(i ->
            persistir(ContribuyenteTestBuilder.porDefecto()
                .rut("1234567" + i + "-" + i)
                .estado(EstadoContribuyente.ACTIVO)
                .build())
        );

        // WHEN
        Page<ContribuyenteResponse> pagina = repository.findByEstado(
            "ACTIVO", PageRequest.of(0, 3)
        );

        // THEN
        assertThat(pagina.getContent()).hasSize(3);
        assertThat(pagina.getTotalElements()).isEqualTo(5);
        assertThat(pagina.getTotalPages()).isEqualTo(2);
    }

    // ── Specifications (filtros dinámicos) ───────────────────────────────

    @Test
    void deberia_FiltrarPorEstado_Cuando_SpecificationAplicada() {
        // GIVEN
        persistir(ContribuyenteTestBuilder.porDefecto().estado(ACTIVO).build());
        persistir(ContribuyenteTestBuilder.porDefecto()
            .rut("99999999-9").estado(INACTIVO).build());

        // WHEN
        Specification<Contribuyente> spec = ContribuyenteSpec.porEstado(ACTIVO);
        List<Contribuyente> resultado = repository.findAll(spec);

        // THEN
        assertThat(resultado).hasSize(1);
        assertThat(resultado.get(0).getEstado()).isEqualTo(ACTIVO);
    }

    @Test
    void deberia_CombinarFiltros_Cuando_MultiplesCriteriosAplicados() {
        // GIVEN
        persistir(ContribuyenteTestBuilder.porDefecto()
            .razonSocial("Empresa Alpha").estado(ACTIVO).build());
        persistir(ContribuyenteTestBuilder.porDefecto()
            .rut("11111111-1").razonSocial("Empresa Beta").estado(ACTIVO).build());
        persistir(ContribuyenteTestBuilder.porDefecto()
            .rut("22222222-2").razonSocial("Empresa Alpha").estado(INACTIVO).build());

        // WHEN — buscar "Alpha" + ACTIVO
        Specification<Contribuyente> spec = Specification
            .where(ContribuyenteSpec.nombreContiene("Alpha"))
            .and(ContribuyenteSpec.porEstado(ACTIVO));

        List<Contribuyente> resultado = repository.findAll(spec);

        // THEN — solo "Empresa Alpha" + ACTIVO
        assertThat(resultado).hasSize(1);
        assertThat(resultado.get(0).getRazonSocial()).contains("Alpha");
    }

    // ── Persistencia y ciclo de vida ─────────────────────────────────────

    @Test
    void deberia_AsignarFechaCreacion_Cuando_SeGuarda() {
        // GIVEN / WHEN
        Contribuyente guardado = repository.save(
            ContribuyenteTestBuilder.porDefecto().build()
        );
        em.flush();
        em.clear(); // limpia caché para forzar reload desde BD

        Contribuyente reload = repository.findById(guardado.getId()).orElseThrow();

        // THEN
        assertThat(reload.getFechaCreacion()).isNotNull();
        assertThat(reload.getFechaUpdate()).isNotNull();
    }
}
```

---

## 4. Mocking de Feign Clients

```java
@WebMvcTest(DeclaracionController.class)
class DeclaracionControllerTest {

    @Autowired MockMvc mockMvc;

    @MockBean DeclaracionService   declaracionService;
    @MockBean ContribuyenteClient  contribuyenteClient;   // Feign client mockeado

    @Test
    void deberia_Retornar200_Cuando_ServicioExternoResponde() throws Exception {
        // GIVEN — mockear la respuesta del ms externo
        ContribuyenteResponse contribuyente = ContribuyenteResponseBuilder.porDefecto().build();
        given(contribuyenteClient.findByRut("12345678-9")).willReturn(contribuyente);
        given(declaracionService.findByRut("12345678-9")).willReturn(List.of());

        // WHEN / THEN
        mockMvc.perform(get("/12345678-9/recurso/v1/declaraciones")
                .header("X-SII-REQUEST-TRACE-ID", "trace-123"))
            .andExpect(status().isOk());
    }

    @Test
    void deberia_Retornar503_Cuando_ServicioExternoFalla() throws Exception {
        // GIVEN — simular caída del ms externo
        given(contribuyenteClient.findByRut(any()))
            .willThrow(new FeignException.ServiceUnavailable(
                "ms-contribuyentes no disponible", null, null, null
            ));

        // WHEN / THEN
        mockMvc.perform(get("/12345678-9/recurso/v1/declaraciones")
                .header("X-SII-REQUEST-TRACE-ID", "trace-123"))
            .andExpect(status().isServiceUnavailable());
    }
}
```

---

## 5. Test Data Builders (Object Mother Pattern)

Centraliza la creación de datos de prueba. Sin `new Contribuyente()` esparcido en los tests.

```java
// ContribuyenteTestBuilder.java — en src/test/java/.../builder/
public class ContribuyenteTestBuilder {

    private Long                id          = 1L;
    private String              rut         = "12345678-9";
    private String              razonSocial = "Empresa Ejemplo S.A.";
    private String              email       = "contacto@ejemplo.cl";
    private EstadoContribuyente estado      = EstadoContribuyente.ACTIVO;

    // Factory method — valores por defecto válidos
    public static ContribuyenteTestBuilder porDefecto() {
        return new ContribuyenteTestBuilder();
    }

    public ContribuyenteTestBuilder id(Long id) {
        this.id = id; return this;
    }
    public ContribuyenteTestBuilder rut(String rut) {
        this.rut = rut; return this;
    }
    public ContribuyenteTestBuilder razonSocial(String razonSocial) {
        this.razonSocial = razonSocial; return this;
    }
    public ContribuyenteTestBuilder estado(EstadoContribuyente estado) {
        this.estado = estado; return this;
    }
    public ContribuyenteTestBuilder inactivo() {
        this.estado = EstadoContribuyente.INACTIVO; return this;
    }

    public Contribuyente build() {
        Contribuyente c = new Contribuyente();
        c.setId(id);
        c.setRut(rut);
        c.setRazonSocial(razonSocial);
        c.setEmail(email);
        c.setEstado(estado);
        return c;
    }
}

// ContribuyenteResponseBuilder.java
public class ContribuyenteResponseBuilder {

    private String              rut         = "12345678-9";
    private String              razonSocial = "Empresa Ejemplo S.A.";
    private EstadoContribuyente estado      = EstadoContribuyente.ACTIVO;
    private LocalDateTime       fechaCreacion = LocalDateTime.now();

    public static ContribuyenteResponseBuilder porDefecto() {
        return new ContribuyenteResponseBuilder();
    }

    public ContribuyenteResponseBuilder rut(String rut) {
        this.rut = rut; return this;
    }
    public ContribuyenteResponseBuilder estado(EstadoContribuyente estado) {
        this.estado = estado; return this;
    }

    public ContribuyenteResponse build() {
        return new ContribuyenteResponse(rut, razonSocial, estado, fechaCreacion);
    }
}
```

---

## 6. Configuración H2 para Tests JPA con Oracle

H2 puede emular Oracle suficientemente para `@DataJpaTest`. Configurar en `src/test/resources/`:

```properties
# application-test.properties
spring.datasource.url=jdbc:h2:mem:testdb;MODE=Oracle;DB_CLOSE_DELAY=-1
spring.datasource.driver-class-name=org.h2.Driver
spring.datasource.username=sa
spring.datasource.password=
spring.jpa.hibernate.ddl-auto=create-drop
spring.jpa.properties.hibernate.dialect=org.hibernate.dialect.H2Dialect
```

```java
// Activar perfil en el test:
@DataJpaTest
@TestPropertySource(locations = "classpath:application-test.properties")
class ContribuyenteRepositoryTest { ... }
```

> **Limitación:** H2 en modo Oracle no soporta `CONNECT BY`, `ROWNUM` en subqueries complejas ni ciertas funciones analíticas. Esas queries se prueban con mocks o se excluyen del slice test.

---

## 7. Assertions sobre ProblemDetail (RFC 9457)

```java
// Helper reutilizable para assertions RFC 9457
protected void assertProblemDetail(
        ResultActions result, int status, String titleContains) throws Exception {
    result
        .andExpect(status().is(status))
        .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
        .andExpect(jsonPath("$.status").value(status))
        .andExpect(jsonPath("$.title").value(containsString(titleContains)))
        .andExpect(jsonPath("$.detail").isNotEmpty())
        .andExpect(jsonPath("$.type").isNotEmpty())
        .andExpect(jsonPath("$.instance").isNotEmpty())
        .andExpect(jsonPath("$.timestamp").isNotEmpty());
}

// Uso:
assertProblemDetail(
    mockMvc.perform(get("/rut-invalid/recurso/v1/contribuyentes")),
    404,
    "no encontrado"
);
```

---

## 8. Anti-patrones de Testing

| Anti-patrón | Por qué es malo | Solución |
|-------------|----------------|----------|
| Test que prueba la implementación, no el comportamiento | Se rompe al refactorizar sin cambiar la funcionalidad | Probar inputs/outputs, no llamadas internas |
| `@SpringBootTest` para todo | Lento, pesado, dificulta el aislamiento | Usar el slice correcto (`@WebMvcTest`, `@DataJpaTest`) |
| `Mockito.when()` sin `verify()` en mocks críticos | No confirma que el mock fue llamado correctamente | Usar `then(mock).should(times(n)).metodo()` |
| Tests sin `// GIVEN / WHEN / THEN` | Difícil entender qué prueba el test | Siempre estructurar en 3 bloques |
| `new Objeto()` esparcido en todos los tests | Cambios en el constructor rompen N tests | Centralizar en `TestBuilder` |
| Tests que dependen entre sí (orden de ejecución) | JUnit no garantiza orden, falla intermitente | Cada test debe ser independiente |
| `Thread.sleep()` en tests | Frágil, lento, no determinista | Usar `Awaitility` o reorganizar el diseño |
| Ignorar el `traceId` ARSII en controller tests | El header puede ser requerido en producción | Siempre incluir headers ARSII en `@WebMvcTest` |
| Probar métodos privados directamente | Viola encapsulamiento, acopla al detalle de impl | Probar via el método público que los llama |
| Tests con nombres como `test1()`, `testOk()` | Sin contexto de qué falla cuando falla | `deberia_{resultado}_cuando_{condicion}()` |

---

## 9. Checklist de Tests

Antes de hacer PR:

### Cobertura mínima
- [ ] Service: casos felices + excepciones de negocio + casos borde
- [ ] Controller: 200/201/204 + 400 (validación) + 404 + 409 + ProblemDetail
- [ ] Repository: derived queries + Specifications si las hay

### Calidad
- [ ] Nombres descriptivos: `deberia_{resultado}_cuando_{condicion}`
- [ ] Estructura Given/When/Then visible en cada test
- [ ] Headers ARSII incluidos en todos los `@WebMvcTest`
- [ ] Sin `new Entidad()` directo — usar `TestBuilder`
- [ ] Cada test es independiente (no depende de otros)
- [ ] Mocks verificados con `then(mock).should()` donde importa

### Errores RFC 9457
- [ ] Tests de 404 verifican `$.status`, `$.title`, `$.detail`, `$.type`
- [ ] Tests de 400 verifican `$.campos` con el campo específico inválido
- [ ] El service no es llamado cuando `@Valid` rechaza el request

---

## Recursos Disponibles

- `resources/ServiceTest.java.tpl` — Unit test de service completo con Mockito
- `resources/ControllerTest.java.tpl` — MockMvc con headers ARSII y assertions RFC 9457
- `resources/RepositoryTest.java.tpl` — @DataJpaTest con Specifications y paginación
- `resources/TestDataBuilder.java.tpl` — Builder y ResponseBuilder reutilizables
