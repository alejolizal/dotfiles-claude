package {paquete}.ms.repository.jpa;

import {paquete}.ms.builder.{Recurso}TestBuilder;
import {paquete}.ms.entity.{Recurso};
import {paquete}.ms.repository.jpa.specification.{Recurso}Spec;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.boot.test.autoconfigure.orm.jpa.TestEntityManager;
import org.springframework.boot.test.autoconfigure.jdbc.AutoConfigureTestDatabase;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.test.context.TestPropertySource;

import java.util.List;
import java.util.Optional;

import static {paquete}.ms.entity.Estado{Recurso}.*;
import static org.assertj.core.api.Assertions.*;

@DataJpaTest
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.ANY) // H2 en lugar de Oracle
@TestPropertySource(properties = {
    "spring.jpa.hibernate.ddl-auto=create-drop",
    "spring.jpa.properties.hibernate.dialect=org.hibernate.dialect.H2Dialect"
})
class {Recurso}RepositoryTest {

    @Autowired {Recurso}Repository   repository;
    @Autowired TestEntityManager     em;

    // ─── Helpers ─────────────────────────────────────────────────────────

    /** Persiste y refresca la entidad desde BD (simula un SELECT real). */
    private {Recurso} persistir({Recurso} entidad) {
        return em.persistFlushFind(entidad);
    }

    @BeforeEach
    void limpiarBD() {
        repository.deleteAll();
        em.flush();
    }

    // ════════════════════════════════════════════════════════════════════
    // Derived queries
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_EncontrarPorCodigo_Cuando_Existe() {
        // GIVEN
        persistir({Recurso}TestBuilder.porDefecto().codigo("COD-001").build());

        // WHEN
        Optional<{Recurso}> resultado = repository.findByCodigo("COD-001");

        // THEN
        assertThat(resultado).isPresent();
        assertThat(resultado.get().getCodigo()).isEqualTo("COD-001");
    }

    @Test
    void deberia_RetornarVacio_Cuando_CodigoNoExiste() {
        Optional<{Recurso}> resultado = repository.findByCodigo("INEXISTENTE");
        assertThat(resultado).isEmpty();
    }

    @Test
    void deberia_RetornarTrue_Cuando_CodigoExiste() {
        // GIVEN
        persistir({Recurso}TestBuilder.porDefecto().codigo("COD-DUP").build());

        // WHEN / THEN
        assertThat(repository.existsByCodigo("COD-DUP")).isTrue();
        assertThat(repository.existsByCodigo("NO-EXISTE")).isFalse();
    }

    @Test
    void deberia_OrdenarPorFechaCreacionDesc_Cuando_HayMultiples() {
        // GIVEN — insertar en orden inverso al esperado
        persistir({Recurso}TestBuilder.porDefecto().codigo("COD-A").build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("COD-B").build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("COD-C").build());

        // WHEN
        List<{Recurso}> resultado = repository.findByEstadoOrderByFechaCreacionDesc(ACTIVO);

        // THEN — el más reciente primero
        assertThat(resultado).hasSize(3);
        assertThat(resultado.get(0).getCodigo()).isEqualTo("COD-C");
    }

    // ════════════════════════════════════════════════════════════════════
    // Paginación
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_PaginarCorrectamente_Cuando_HayMasRegistrosQueElTamano() {
        // GIVEN — 7 registros, páginas de 3
        for (int i = 1; i <= 7; i++) {
            persistir({Recurso}TestBuilder.porDefecto()
                .codigo("COD-" + String.format("%02d", i))
                .build());
        }

        // WHEN — página 0
        Page<{Recurso}> pagina0 = repository.findAll(
            PageRequest.of(0, 3, Sort.by("codigo"))
        );
        // página 2 (última)
        Page<{Recurso}> pagina2 = repository.findAll(
            PageRequest.of(2, 3, Sort.by("codigo"))
        );

        // THEN
        assertThat(pagina0.getContent()).hasSize(3);
        assertThat(pagina0.getTotalElements()).isEqualTo(7);
        assertThat(pagina0.getTotalPages()).isEqualTo(3);
        assertThat(pagina2.getContent()).hasSize(1); // solo 1 en la última página
    }

    // ════════════════════════════════════════════════════════════════════
    // Specifications (filtros dinámicos)
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_FiltrarPorEstado_Cuando_SpecificationAplicada() {
        // GIVEN
        persistir({Recurso}TestBuilder.porDefecto().codigo("A1").estado(ACTIVO).build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("A2").estado(ACTIVO).build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("I1").estado(INACTIVO).build());

        // WHEN
        List<{Recurso}> activos = repository.findAll({Recurso}Spec.porEstado(ACTIVO));

        // THEN
        assertThat(activos).hasSize(2);
        assertThat(activos).allMatch(r -> r.getEstado() == ACTIVO);
    }

    @Test
    void deberia_FiltrarPorNombreContiene_Cuando_SpecificationAplicada() {
        // GIVEN
        persistir({Recurso}TestBuilder.porDefecto().codigo("C1").nombre("Empresa Alpha").build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("C2").nombre("Empresa Beta").build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("C3").nombre("Corporación Gamma").build());

        // WHEN
        List<{Recurso}> resultado = repository.findAll(
            {Recurso}Spec.nombreContiene("Empresa")
        );

        // THEN
        assertThat(resultado).hasSize(2);
        assertThat(resultado).allMatch(r -> r.getNombre().contains("Empresa"));
    }

    @Test
    void deberia_CombinarMultiplesSpecifications_Cuando_FiltrosCompuestos() {
        // GIVEN
        persistir({Recurso}TestBuilder.porDefecto().codigo("T1")
            .nombre("Alpha").estado(ACTIVO).build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("T2")
            .nombre("Alpha").estado(INACTIVO).build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("T3")
            .nombre("Beta").estado(ACTIVO).build());

        // WHEN — "Alpha" + ACTIVO → solo T1
        Specification<{Recurso}> spec = Specification
            .where({Recurso}Spec.nombreContiene("Alpha"))
            .and({Recurso}Spec.porEstado(ACTIVO));

        List<{Recurso}> resultado = repository.findAll(spec);

        // THEN
        assertThat(resultado).hasSize(1);
        assertThat(resultado.get(0).getCodigo()).isEqualTo("T1");
    }

    @Test
    void deberia_RetornarTodos_Cuando_SpecificationEsNull() {
        // GIVEN
        persistir({Recurso}TestBuilder.porDefecto().codigo("X1").build());
        persistir({Recurso}TestBuilder.porDefecto().codigo("X2").build());

        // WHEN — sin filtros (Specification null = sin WHERE)
        List<{Recurso}> resultado = repository.findAll(
            Specification.where(null)
        );

        // THEN
        assertThat(resultado).hasSize(2);
    }

    // ════════════════════════════════════════════════════════════════════
    // Ciclo de vida JPA (@PrePersist, @PreUpdate)
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_AsignarFechasAutomaticamente_Cuando_SeGuarda() {
        // GIVEN / WHEN
        {Recurso} guardado = repository.save(
            {Recurso}TestBuilder.porDefecto().build()
        );
        em.flush();
        em.clear();

        {Recurso} reload = repository.findById(guardado.getId()).orElseThrow();

        // THEN
        assertThat(reload.getFechaCreacion()).isNotNull();
        assertThat(reload.getFechaUpdate()).isNotNull();
    }

    @Test
    void deberia_ActualizarFechaUpdate_Cuando_SeModifica() throws InterruptedException {
        // GIVEN
        {Recurso} guardado = persistir({Recurso}TestBuilder.porDefecto().build());
        var fechaOriginal = guardado.getFechaUpdate();

        Thread.sleep(10); // pequeña pausa para diferenciar timestamps

        // WHEN
        guardado.setNombre("Nombre modificado");
        repository.save(guardado);
        em.flush();
        em.clear();

        {Recurso} reload = repository.findById(guardado.getId()).orElseThrow();

        // THEN
        assertThat(reload.getFechaUpdate()).isAfter(fechaOriginal);
        assertThat(reload.getFechaCreacion()).isEqualTo(guardado.getFechaCreacion()); // no cambia
    }
}
