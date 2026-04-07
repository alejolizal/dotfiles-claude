// ═══════════════════════════════════════════════════════════════════════
// INTERFAZ — el contrato. Define el QUÉ, no el CÓMO.
// Javadoc aquí, no en la implementación.
// ═══════════════════════════════════════════════════════════════════════
package {paquete}.ms.service;

import {paquete}.ms.dto.request.{Recurso}CreateRequest;
import {paquete}.ms.dto.request.{Recurso}SearchRequest;
import {paquete}.ms.dto.request.{Recurso}UpdateRequest;
import {paquete}.ms.dto.response.{Recurso}Response;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;

public interface {Recurso}Service {

    /**
     * Retorna un {recurso} por su identificador único.
     *
     * @param id identificador del {recurso}
     * @return datos del {recurso}
     * @throws ResourceNotFoundException si no existe
     */
    {Recurso}Response findById(Long id);

    /**
     * Busca {recurso}s con filtros opcionales y paginación.
     *
     * @param filtros criterios de búsqueda (todos opcionales)
     * @param pageable configuración de paginación y ordenamiento
     * @return página de resultados
     */
    Page<{Recurso}Response> buscar({Recurso}SearchRequest filtros, Pageable pageable);

    /**
     * Crea un nuevo {recurso}.
     *
     * @param request datos del nuevo {recurso}
     * @return {recurso} creado con su identificador asignado
     * @throws ConflictException si ya existe un {recurso} con el mismo identificador único
     */
    {Recurso}Response crear({Recurso}CreateRequest request);

    /**
     * Actualiza los datos de un {recurso} existente.
     * Solo actualiza los campos presentes en el request (PATCH semántico).
     *
     * @param id      identificador del {recurso} a actualizar
     * @param request campos a actualizar
     * @return {recurso} actualizado
     * @throws ResourceNotFoundException si no existe
     */
    {Recurso}Response actualizar(Long id, {Recurso}UpdateRequest request);

    /**
     * Elimina un {recurso} por su identificador.
     *
     * @param id identificador del {recurso} a eliminar
     * @throws ResourceNotFoundException si no existe
     */
    void eliminar(Long id);
}


// ═══════════════════════════════════════════════════════════════════════
// IMPLEMENTACIÓN — el CÓMO. Sin Javadoc (ya está en la interfaz).
// ═══════════════════════════════════════════════════════════════════════
package {paquete}.ms.service.impl;

import {paquete}.ms.dto.request.{Recurso}CreateRequest;
import {paquete}.ms.dto.request.{Recurso}SearchRequest;
import {paquete}.ms.dto.request.{Recurso}UpdateRequest;
import {paquete}.ms.dto.response.{Recurso}Response;
import {paquete}.ms.entity.{Recurso};
import {paquete}.ms.exception.ConflictException;
import {paquete}.ms.exception.ResourceNotFoundException;
import {paquete}.ms.mapper.{Recurso}Mapper;
import {paquete}.ms.repository.jpa.{Recurso}Repository;
import {paquete}.ms.repository.jpa.specification.{Recurso}Spec;
import {paquete}.ms.service.{Recurso}Service;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)     // Default lectura → más eficiente (no abre tx de escritura)
public class {Recurso}ServiceImpl implements {Recurso}Service {

    private final {Recurso}Repository repository;
    private final {Recurso}Mapper     mapper;

    @Override
    public {Recurso}Response findById(Long id) {
        return repository.findById(id)
            .map(mapper::toResponse)
            .orElseThrow(() -> new ResourceNotFoundException("{Recurso}", id));
    }

    @Override
    public Page<{Recurso}Response> buscar({Recurso}SearchRequest filtros, Pageable pageable) {
        Specification<{Recurso}> spec = {Recurso}Spec.build(filtros);
        return repository.findAll(spec, pageable)
                         .map(mapper::toResponse);
    }

    @Override
    @Transactional                  // Escritura: sobrescribe readOnly=true
    public {Recurso}Response crear({Recurso}CreateRequest request) {
        // Regla de negocio: verificar unicidad antes de persistir
        if (repository.existsByCodigo(request.getCodigo()))
            throw new ConflictException("Ya existe un {recurso} con código: " + request.getCodigo());

        {Recurso} entity = mapper.toEntity(request);
        return mapper.toResponse(repository.save(entity));
    }

    @Override
    @Transactional
    public {Recurso}Response actualizar(Long id, {Recurso}UpdateRequest request) {
        {Recurso} entity = repository.findById(id)
            .orElseThrow(() -> new ResourceNotFoundException("{Recurso}", id));

        // updateFromRequest ignora campos null del request (PATCH semántico)
        mapper.updateFromRequest(request, entity);

        // No llamar save() — JPA detecta el dirty entity y hace UPDATE al final de la tx
        return mapper.toResponse(entity);
    }

    @Override
    @Transactional
    public void eliminar(Long id) {
        if (!repository.existsById(id))
            throw new ResourceNotFoundException("{Recurso}", id);
        repository.deleteById(id);
    }
}
