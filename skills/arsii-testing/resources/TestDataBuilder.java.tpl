// ═══════════════════════════════════════════════════════════════════════
// ENTITY BUILDER — src/test/java/{paquete}/ms/builder/{Recurso}TestBuilder.java
//
// Centraliza la creación de entidades de prueba.
// Los valores por defecto son siempre válidos para pasar validaciones.
// Cada test personaliza solo lo que le importa.
// ═══════════════════════════════════════════════════════════════════════
package {paquete}.ms.builder;

import {paquete}.ms.entity.{Recurso};
import {paquete}.ms.entity.Estado{Recurso};

public class {Recurso}TestBuilder {

    // Valores por defecto: siempre válidos
    private Long            id          = 1L;
    private String          codigo      = "COD-TEST-001";
    private String          nombre      = "Nombre de Prueba";
    private String          descripcion = "Descripción de prueba para tests";
    private Estado{Recurso} estado      = Estado{Recurso}.ACTIVO;

    // Factory method — punto de entrada único
    public static {Recurso}TestBuilder porDefecto() {
        return new {Recurso}TestBuilder();
    }

    // Fluent setters
    public {Recurso}TestBuilder id(Long id) {
        this.id = id; return this;
    }
    public {Recurso}TestBuilder codigo(String codigo) {
        this.codigo = codigo; return this;
    }
    public {Recurso}TestBuilder nombre(String nombre) {
        this.nombre = nombre; return this;
    }
    public {Recurso}TestBuilder descripcion(String descripcion) {
        this.descripcion = descripcion; return this;
    }
    public {Recurso}TestBuilder estado(Estado{Recurso} estado) {
        this.estado = estado; return this;
    }

    // Shortcuts semánticos — mejoran legibilidad del test
    public {Recurso}TestBuilder inactivo() {
        return this.estado(Estado{Recurso}.INACTIVO);
    }
    public {Recurso}TestBuilder bloqueado() {
        return this.estado(Estado{Recurso}.BLOQUEADO);
    }
    public {Recurso}TestBuilder sinDescripcion() {
        this.descripcion = null; return this;
    }

    public {Recurso} build() {
        {Recurso} entidad = new {Recurso}();
        entidad.setId(id);
        entidad.setCodigo(codigo);
        entidad.setNombre(nombre);
        entidad.setDescripcion(descripcion);
        entidad.setEstado(estado);
        return entidad;
    }
}


// ═══════════════════════════════════════════════════════════════════════
// RESPONSE BUILDER — src/test/java/{paquete}/ms/builder/{Recurso}ResponseBuilder.java
//
// Builder para DTOs de respuesta. Útil en tests de controller y service
// donde se mockea lo que retorna el service/mapper.
// ═══════════════════════════════════════════════════════════════════════
package {paquete}.ms.builder;

import {paquete}.ms.dto.response.{Recurso}Response;
import {paquete}.ms.entity.Estado{Recurso};

import java.time.LocalDateTime;

public class {Recurso}ResponseBuilder {

    private Long            id            = 1L;
    private String          codigo        = "COD-TEST-001";
    private String          nombre        = "Nombre de Prueba";
    private Estado{Recurso} estado        = Estado{Recurso}.ACTIVO;
    private LocalDateTime   fechaCreacion = LocalDateTime.of(2025, 1, 15, 10, 0, 0);

    public static {Recurso}ResponseBuilder porDefecto() {
        return new {Recurso}ResponseBuilder();
    }

    public {Recurso}ResponseBuilder id(Long id) {
        this.id = id; return this;
    }
    public {Recurso}ResponseBuilder codigo(String codigo) {
        this.codigo = codigo; return this;
    }
    public {Recurso}ResponseBuilder nombre(String nombre) {
        this.nombre = nombre; return this;
    }
    public {Recurso}ResponseBuilder estado(Estado{Recurso} estado) {
        this.estado = estado; return this;
    }
    public {Recurso}ResponseBuilder inactivo() {
        return this.estado(Estado{Recurso}.INACTIVO);
    }

    public {Recurso}Response build() {
        // {Recurso}Response es un record — constructor directo
        return new {Recurso}Response(id, codigo, nombre, estado, fechaCreacion);
    }
}


// ═══════════════════════════════════════════════════════════════════════
// REQUEST BUILDER — src/test/java/{paquete}/ms/builder/{Recurso}RequestBuilder.java
//
// Builder para DTOs de request. Útil para variar campos en tests parametrizados.
// ═══════════════════════════════════════════════════════════════════════
package {paquete}.ms.builder;

import {paquete}.ms.dto.request.{Recurso}CreateRequest;
import {paquete}.ms.dto.request.{Recurso}UpdateRequest;

public class {Recurso}RequestBuilder {

    private String codigo      = "COD-TEST-001";
    private String nombre      = "Nombre de Prueba";
    private String descripcion = "Descripción de prueba";

    public static {Recurso}RequestBuilder porDefecto() {
        return new {Recurso}RequestBuilder();
    }

    public {Recurso}RequestBuilder codigo(String codigo) {
        this.codigo = codigo; return this;
    }
    public {Recurso}RequestBuilder nombre(String nombre) {
        this.nombre = nombre; return this;
    }
    public {Recurso}RequestBuilder sinCodigo() {
        this.codigo = null; return this;
    }
    public {Recurso}RequestBuilder sinNombre() {
        this.nombre = null; return this;
    }

    public {Recurso}CreateRequest buildCreate() {
        return new {Recurso}CreateRequest(codigo, nombre, descripcion);
    }

    public {Recurso}UpdateRequest buildUpdate() {
        return new {Recurso}UpdateRequest(nombre, descripcion);
    }
}
