package {paquete}.ms.service;

import {paquete}.ms.builder.{Recurso}TestBuilder;
import {paquete}.ms.builder.{Recurso}ResponseBuilder;
import {paquete}.ms.dto.request.{Recurso}CreateRequest;
import {paquete}.ms.dto.request.{Recurso}UpdateRequest;
import {paquete}.ms.dto.response.{Recurso}Response;
import {paquete}.ms.entity.{Recurso};
import {paquete}.ms.exception.BusinessRuleException;
import {paquete}.ms.exception.ConflictException;
import {paquete}.ms.exception.ResourceNotFoundException;
import {paquete}.ms.mapper.{Recurso}Mapper;
import {paquete}.ms.repository.jpa.{Recurso}Repository;
import {paquete}.ms.service.impl.{Recurso}ServiceImpl;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.jpa.domain.Specification;

import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.BDDMockito.*;

@ExtendWith(MockitoExtension.class)
class {Recurso}ServiceTest {

    @Mock {Recurso}Repository repository;
    @Mock {Recurso}Mapper     mapper;

    @InjectMocks {Recurso}ServiceImpl service;

    // ════════════════════════════════════════════════════════════════════
    // findById
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_RetornarResponse_Cuando_IdExiste() {
        // GIVEN
        Long id       = 1L;
        {Recurso}         entity   = {Recurso}TestBuilder.porDefecto().build();
        {Recurso}Response response = {Recurso}ResponseBuilder.porDefecto().build();
        given(repository.findById(id)).willReturn(Optional.of(entity));
        given(mapper.toResponse(entity)).willReturn(response);

        // WHEN
        {Recurso}Response resultado = service.findById(id);

        // THEN
        assertThat(resultado).isNotNull();
        then(repository).should(times(1)).findById(id);
        then(mapper).should(times(1)).toResponse(entity);
    }

    @Test
    void deberia_LanzarNotFoundException_Cuando_IdNoExiste() {
        // GIVEN
        Long id = 999L;
        given(repository.findById(id)).willReturn(Optional.empty());

        // WHEN / THEN
        assertThatThrownBy(() -> service.findById(id))
            .isInstanceOf(ResourceNotFoundException.class)
            .hasMessageContaining(String.valueOf(id));

        then(mapper).shouldHaveNoInteractions();
    }

    // ════════════════════════════════════════════════════════════════════
    // buscar (Specification + Pageable)
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_RetornarPagina_Cuando_HayResultados() {
        // GIVEN
        List<{Recurso}> entities = List.of(
            {Recurso}TestBuilder.porDefecto().build(),
            {Recurso}TestBuilder.porDefecto().id(2L).build()
        );
        Page<{Recurso}> paginaEntities = new PageImpl<>(entities);
        given(repository.findAll(any(Specification.class), any(PageRequest.class)))
            .willReturn(paginaEntities);
        given(mapper.toResponse(any({Recurso}.class)))
            .willReturn({Recurso}ResponseBuilder.porDefecto().build());

        // WHEN
        Page<{Recurso}Response> resultado = service.buscar(
            new {Recurso}SearchRequest(null, null),
            PageRequest.of(0, 10)
        );

        // THEN
        assertThat(resultado.getContent()).hasSize(2);
        assertThat(resultado.getTotalElements()).isEqualTo(2);
    }

    @Test
    void deberia_RetornarPaginaVacia_Cuando_NoHayResultados() {
        // GIVEN
        given(repository.findAll(any(Specification.class), any(PageRequest.class)))
            .willReturn(Page.empty());

        // WHEN
        Page<{Recurso}Response> resultado = service.buscar(
            new {Recurso}SearchRequest(null, null),
            PageRequest.of(0, 10)
        );

        // THEN
        assertThat(resultado.getContent()).isEmpty();
        assertThat(resultado.getTotalElements()).isZero();
    }

    // ════════════════════════════════════════════════════════════════════
    // crear
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_CrearYRetornarResponse_Cuando_DatosValidos() {
        // GIVEN
        {Recurso}CreateRequest request  = new {Recurso}CreateRequest("COD-001", "Nombre válido");
        {Recurso}              entity   = {Recurso}TestBuilder.porDefecto().build();
        {Recurso}Response      response = {Recurso}ResponseBuilder.porDefecto().build();
        given(repository.existsByCodigo(request.codigo())).willReturn(false);
        given(mapper.toEntity(request)).willReturn(entity);
        given(repository.save(entity)).willReturn(entity);
        given(mapper.toResponse(entity)).willReturn(response);

        // WHEN
        {Recurso}Response resultado = service.crear(request);

        // THEN
        assertThat(resultado).isNotNull();
        then(repository).should(times(1)).save(entity);
    }

    @Test
    void deberia_LanzarConflictException_Cuando_CodigoYaExiste() {
        // GIVEN
        {Recurso}CreateRequest request = new {Recurso}CreateRequest("COD-DUP", "Nombre");
        given(repository.existsByCodigo("COD-DUP")).willReturn(true);

        // WHEN / THEN
        assertThatThrownBy(() -> service.crear(request))
            .isInstanceOf(ConflictException.class);

        // El save nunca debe ser llamado
        then(repository).should(never()).save(any());
        then(mapper).shouldHaveNoInteractions();
    }

    // ════════════════════════════════════════════════════════════════════
    // actualizar
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_ActualizarEntidad_Cuando_IdExiste() {
        // GIVEN
        Long id = 1L;
        {Recurso}            entity  = {Recurso}TestBuilder.porDefecto().build();
        {Recurso}UpdateRequest update = new {Recurso}UpdateRequest("Nuevo Nombre");
        given(repository.findById(id)).willReturn(Optional.of(entity));
        given(mapper.toResponse(entity)).willReturn({Recurso}ResponseBuilder.porDefecto().build());

        // WHEN
        service.actualizar(id, update);

        // THEN — mapper.updateFromRequest debe ser llamado (dirty check de JPA, sin save())
        then(mapper).should(times(1)).updateFromRequest(update, entity);
        then(repository).should(never()).save(any()); // JPA dirty check, no save explícito
    }

    // ════════════════════════════════════════════════════════════════════
    // eliminar
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_EliminarEntidad_Cuando_IdExiste() {
        // GIVEN
        Long id = 1L;
        given(repository.existsById(id)).willReturn(true);

        // WHEN
        service.eliminar(id);

        // THEN
        then(repository).should(times(1)).deleteById(id);
    }

    @Test
    void deberia_LanzarNotFoundException_Cuando_EliminarIdInexistente() {
        // GIVEN
        Long id = 999L;
        given(repository.existsById(id)).willReturn(false);

        // WHEN / THEN
        assertThatThrownBy(() -> service.eliminar(id))
            .isInstanceOf(ResourceNotFoundException.class);

        then(repository).should(never()).deleteById(any());
    }
}
