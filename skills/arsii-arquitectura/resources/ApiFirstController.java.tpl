package {paquete}.ms.controller;

import {paquete}.ms.dto.request.{Recurso}CreateRequest;
import {paquete}.ms.dto.request.{Recurso}SearchRequest;
import {paquete}.ms.dto.request.{Recurso}UpdateRequest;
import {paquete}.ms.dto.response.{Recurso}Response;
import {paquete}.ms.service.{Recurso}Service;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.headers.Header;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.responses.ApiResponses;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;

import java.net.URI;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;

/**
 * API REST para gestión de {Recurso}s.
 *
 * Richardson Maturity Level 2:
 *  - Recursos en URL
 *  - Verbos HTTP semánticos (GET, POST, PUT, PATCH, DELETE)
 *  - Códigos de status correctos (200, 201, 204, 400, 404, 409, 500)
 *  - Errores en formato RFC 9457 (ProblemDetail)
 *
 * El controller es DELGADO: recibe, delega al service y retorna.
 * Sin lógica de negocio. Sin try-catch de negocio.
 */
@Slf4j
@RestController
@RequiredArgsConstructor
@RequestMapping("{rut}-{dv}/recurso/v1/{recurso}s")
@Tag(name = "{Recurso}", description = "Gestión de {recurso}s")
public class {Recurso}Controller {

    private static final DateTimeFormatter TRACE_FMT =
        DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss");

    private final {Recurso}Service {recurso}Service;

    // ─── GET — Buscar con filtros opcionales ─────────────────────────────
    // Richardson L2: GET + 200 OK. Filtros en query params, no en body.

    @Operation(
        summary     = "Buscar {recurso}s",
        description = "Retorna una página de {recurso}s según los filtros indicados. Todos los filtros son opcionales."
    )
    @ApiResponses({
        @ApiResponse(responseCode = "200", description = "Resultados encontrados"),
        @ApiResponse(responseCode = "400", description = "Parámetros inválidos",
            content = @Content(schema = @Schema(implementation = ProblemDetail.class)))
    })
    @GetMapping
    public ResponseEntity<Page<{Recurso}Response>> buscar(
            @PathVariable String rut,
            @PathVariable String dv,
            @ModelAttribute {Recurso}SearchRequest filtros,
            @PageableDefault(size = 20, sort = "fechaCreacion") Pageable pageable,
            @RequestHeader(value = "X-SII-REQUEST-TRACE-ID",      defaultValue = "") String traceId,
            @RequestHeader(value = "X-SII-SESSION-USER-ID",       defaultValue = "") String userId,
            @RequestHeader(value = "X-SII-SESSION-USER-PROFILES", defaultValue = "") String profiles
    ) {
        logTraza(traceId, rut, dv, "buscar");
        return ResponseEntity.ok({recurso}Service.buscar(filtros, pageable));
    }

    // ─── GET /{id} — Obtener uno ─────────────────────────────────────────

    @Operation(summary = "Obtener {recurso} por ID")
    @ApiResponses({
        @ApiResponse(responseCode = "200", description = "{Recurso} encontrado"),
        @ApiResponse(responseCode = "404", description = "{Recurso} no existe",
            content = @Content(schema = @Schema(implementation = ProblemDetail.class)))
    })
    @GetMapping("/{id}")
    public ResponseEntity<{Recurso}Response> findById(
            @PathVariable String rut,
            @PathVariable String dv,
            @Parameter(description = "ID del {recurso}") @PathVariable Long id,
            @RequestHeader(value = "X-SII-REQUEST-TRACE-ID",      defaultValue = "") String traceId,
            @RequestHeader(value = "X-SII-SESSION-USER-ID",       defaultValue = "") String userId,
            @RequestHeader(value = "X-SII-SESSION-USER-PROFILES", defaultValue = "") String profiles
    ) {
        logTraza(traceId, rut, dv, "findById id=" + id);
        return ResponseEntity.ok({recurso}Service.findById(id));
    }

    // ─── POST — Crear ────────────────────────────────────────────────────
    // Richardson L2: POST + 201 Created + Location header.

    @Operation(summary = "Crear {recurso}")
    @ApiResponses({
        @ApiResponse(responseCode = "201", description = "{Recurso} creado",
            headers = @Header(name = "Location", description = "URL del nuevo recurso")),
        @ApiResponse(responseCode = "400", description = "Request inválido",
            content = @Content(schema = @Schema(implementation = ProblemDetail.class))),
        @ApiResponse(responseCode = "409", description = "{Recurso} ya existe",
            content = @Content(schema = @Schema(implementation = ProblemDetail.class)))
    })
    @PostMapping
    public ResponseEntity<{Recurso}Response> crear(
            @PathVariable String rut,
            @PathVariable String dv,
            @Valid @RequestBody {Recurso}CreateRequest request,
            @RequestHeader(value = "X-SII-REQUEST-TRACE-ID",      defaultValue = "") String traceId,
            @RequestHeader(value = "X-SII-SESSION-USER-ID",       defaultValue = "") String userId,
            @RequestHeader(value = "X-SII-SESSION-USER-PROFILES", defaultValue = "") String profiles
    ) {
        logTraza(traceId, rut, dv, "crear");
        {Recurso}Response creado = {recurso}Service.crear(request);

        URI location = ServletUriComponentsBuilder
            .fromCurrentRequest()
            .path("/{id}")
            .buildAndExpand(creado.id())
            .toUri();

        return ResponseEntity.created(location).body(creado);
    }

    // ─── PATCH /{id} — Actualizar parcial ────────────────────────────────
    // Usar PATCH (no PUT) cuando la actualización es parcial.
    // PUT solo si siempre se envía el recurso completo.

    @Operation(summary = "Actualizar {recurso}", description = "Actualiza solo los campos enviados (parcial).")
    @ApiResponses({
        @ApiResponse(responseCode = "200", description = "{Recurso} actualizado"),
        @ApiResponse(responseCode = "404", description = "{Recurso} no existe",
            content = @Content(schema = @Schema(implementation = ProblemDetail.class)))
    })
    @PatchMapping("/{id}")
    public ResponseEntity<{Recurso}Response> actualizar(
            @PathVariable String rut,
            @PathVariable String dv,
            @PathVariable Long id,
            @Valid @RequestBody {Recurso}UpdateRequest request,
            @RequestHeader(value = "X-SII-REQUEST-TRACE-ID",      defaultValue = "") String traceId,
            @RequestHeader(value = "X-SII-SESSION-USER-ID",       defaultValue = "") String userId,
            @RequestHeader(value = "X-SII-SESSION-USER-PROFILES", defaultValue = "") String profiles
    ) {
        logTraza(traceId, rut, dv, "actualizar id=" + id);
        return ResponseEntity.ok({recurso}Service.actualizar(id, request));
    }

    // ─── DELETE /{id} ────────────────────────────────────────────────────
    // Richardson L2: DELETE + 204 No Content (sin body en la respuesta).

    @Operation(summary = "Eliminar {recurso}")
    @ApiResponses({
        @ApiResponse(responseCode = "204", description = "{Recurso} eliminado"),
        @ApiResponse(responseCode = "404", description = "{Recurso} no existe",
            content = @Content(schema = @Schema(implementation = ProblemDetail.class)))
    })
    @DeleteMapping("/{id}")
    public ResponseEntity<Void> eliminar(
            @PathVariable String rut,
            @PathVariable String dv,
            @PathVariable Long id,
            @RequestHeader(value = "X-SII-REQUEST-TRACE-ID",      defaultValue = "") String traceId,
            @RequestHeader(value = "X-SII-SESSION-USER-ID",       defaultValue = "") String userId,
            @RequestHeader(value = "X-SII-SESSION-USER-PROFILES", defaultValue = "") String profiles
    ) {
        logTraza(traceId, rut, dv, "eliminar id=" + id);
        {recurso}Service.eliminar(id);
        return ResponseEntity.noContent().build();
    }

    // ─── Trazabilidad institucional ARSII ───────────────────────────────
    // Obligatorio en endpoints que procesan datos de contribuyentes.

    private void logTraza(String traceId, String rut, String dv, String operacion) {
        String fecha = LocalDateTime.now().format(TRACE_FMT);
        log.info("""
            {"idTrazabilidad":"%s","fecha":"%s","trazabilidad":"arsii-extension",\
            "extension":{"rut":"%s-%s","operacion":"%s"}}
            """.formatted(traceId, fecha, rut, dv, operacion).strip());
    }
}
