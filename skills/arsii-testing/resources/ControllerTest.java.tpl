package {paquete}.ms.controller;

import {paquete}.ms.builder.{Recurso}ResponseBuilder;
import {paquete}.ms.dto.request.{Recurso}CreateRequest;
import {paquete}.ms.dto.request.{Recurso}UpdateRequest;
import {paquete}.ms.dto.response.{Recurso}Response;
import {paquete}.ms.exception.ConflictException;
import {paquete}.ms.exception.ResourceNotFoundException;
import {paquete}.ms.service.{Recurso}Service;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.util.List;

import static org.hamcrest.Matchers.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.BDDMockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest({Recurso}Controller.class)
class {Recurso}ControllerTest {

    @Autowired MockMvc       mockMvc;
    @Autowired ObjectMapper  objectMapper;

    @MockBean {Recurso}Service service;

    // ─── Headers ARSII — reutilizar en cada test ─────────────────────────

    private static final String TRACE_ID   = "2601725c-237e-43a8-bb87-1ea88946810e";
    private static final String USER_ID    = "12345678-9";
    private static final String USER_PROF  = "CONTRIB";
    private static final String AUTH_TYPE  = "CU";

    /** Agrega los headers ARSII estándar a cualquier request MockMvc. */
    private MockHttpServletRequestBuilder conHeadersArsii(MockHttpServletRequestBuilder req) {
        return req
            .header("X-SII-REQUEST-TRACE-ID",       TRACE_ID)
            .header("X-SII-SESSION-USER-ID",         USER_ID)
            .header("X-SII-SESSION-USER-PROFILES",   USER_PROF)
            .header("X-SII-SESSION-USER-AUTH-TYPE",  AUTH_TYPE);
    }

    /** Helper: assertions RFC 9457 completas. */
    private void assertProblemDetail(ResultActions result, int status) throws Exception {
        result
            .andExpect(status().is(status))
            .andExpect(jsonPath("$.status").value(status))
            .andExpect(jsonPath("$.title").isNotEmpty())
            .andExpect(jsonPath("$.detail").isNotEmpty())
            .andExpect(jsonPath("$.type").isNotEmpty())
            .andExpect(jsonPath("$.instance").isNotEmpty());
    }

    // ════════════════════════════════════════════════════════════════════
    // GET — buscar (paginado)
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_Retornar200_Cuando_BusquedaConResultados() throws Exception {
        // GIVEN
        List<{Recurso}Response> items = List.of({Recurso}ResponseBuilder.porDefecto().build());
        given(service.buscar(any(), any())).willReturn(new PageImpl<>(items));

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                get("/12345678-9/recurso/v1/{recurso}s")
                    .accept(MediaType.APPLICATION_JSON)))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.content").isArray())
            .andExpect(jsonPath("$.content", hasSize(1)))
            .andExpect(jsonPath("$.totalElements").value(1));
    }

    @Test
    void deberia_Retornar200PaginaVacia_Cuando_NoHayResultados() throws Exception {
        // GIVEN
        given(service.buscar(any(), any())).willReturn(Page.empty());

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                get("/12345678-9/recurso/v1/{recurso}s")
                    .accept(MediaType.APPLICATION_JSON)))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.content").isArray())
            .andExpect(jsonPath("$.content", hasSize(0)))
            .andExpect(jsonPath("$.totalElements").value(0));
    }

    // ════════════════════════════════════════════════════════════════════
    // GET /{id}
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_Retornar200_Cuando_IdExiste() throws Exception {
        // GIVEN
        {Recurso}Response response = {Recurso}ResponseBuilder.porDefecto().build();
        given(service.findById(1L)).willReturn(response);

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                get("/12345678-9/recurso/v1/{recurso}s/1")
                    .accept(MediaType.APPLICATION_JSON)))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.id").value(1));
    }

    @Test
    void deberia_Retornar404_Cuando_IdNoExiste() throws Exception {
        // GIVEN
        given(service.findById(999L))
            .willThrow(new ResourceNotFoundException("{Recurso}", 999L));

        // WHEN / THEN
        ResultActions result = mockMvc.perform(conHeadersArsii(
            get("/12345678-9/recurso/v1/{recurso}s/999")
                .accept(MediaType.APPLICATION_PROBLEM_JSON)));

        assertProblemDetail(result, 404);
        result.andExpect(jsonPath("$.title").value(containsString("no encontrado")));
    }

    // ════════════════════════════════════════════════════════════════════
    // POST — crear
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_Retornar201_Cuando_CreacionExitosa() throws Exception {
        // GIVEN
        {Recurso}CreateRequest request  = new {Recurso}CreateRequest("COD-001", "Nombre válido");
        {Recurso}Response      response = {Recurso}ResponseBuilder.porDefecto().build();
        given(service.crear(any())).willReturn(response);

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                post("/12345678-9/recurso/v1/{recurso}s")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(objectMapper.writeValueAsString(request))))
            .andExpect(status().isCreated())
            .andExpect(header().exists("Location"))          // Location header obligatorio en 201
            .andExpect(header().string("Location", containsString("/{recurso}s/")))
            .andExpect(jsonPath("$.id").isNotEmpty());
    }

    @Test
    void deberia_Retornar400_Cuando_CampoRequeridoEsNulo() throws Exception {
        // GIVEN — request con campo @NotBlank nulo
        String requestInvalido = """
            { "codigo": null, "nombre": "Nombre válido" }
            """;

        // WHEN / THEN
        ResultActions result = mockMvc.perform(conHeadersArsii(
            post("/12345678-9/recurso/v1/{recurso}s")
                .contentType(MediaType.APPLICATION_JSON)
                .content(requestInvalido)));

        assertProblemDetail(result, 400);
        result.andExpect(jsonPath("$.campos.codigo").isNotEmpty()); // campo específico reportado

        // El service NO debe ser llamado si el request es inválido
        then(service).shouldHaveNoInteractions();
    }

    @Test
    void deberia_Retornar400_Cuando_BodyEsInvalido() throws Exception {
        // GIVEN — JSON malformado
        String jsonMalformado = "{ codigo: sin-comillas }";

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                post("/12345678-9/recurso/v1/{recurso}s")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(jsonMalformado)))
            .andExpect(status().isBadRequest());
    }

    @Test
    void deberia_Retornar409_Cuando_CodigoDuplicado() throws Exception {
        // GIVEN
        {Recurso}CreateRequest request = new {Recurso}CreateRequest("COD-DUP", "Nombre");
        given(service.crear(any())).willThrow(new ConflictException("Código ya registrado"));

        // WHEN / THEN
        ResultActions result = mockMvc.perform(conHeadersArsii(
            post("/12345678-9/recurso/v1/{recurso}s")
                .contentType(MediaType.APPLICATION_JSON)
                .content(objectMapper.writeValueAsString(request))));

        assertProblemDetail(result, 409);
    }

    // ════════════════════════════════════════════════════════════════════
    // PATCH /{id} — actualizar parcial
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_Retornar200_Cuando_ActualizacionExitosa() throws Exception {
        // GIVEN
        {Recurso}UpdateRequest request  = new {Recurso}UpdateRequest("Nombre actualizado");
        {Recurso}Response      response = {Recurso}ResponseBuilder.porDefecto().build();
        given(service.actualizar(eq(1L), any())).willReturn(response);

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                patch("/12345678-9/recurso/v1/{recurso}s/1")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(objectMapper.writeValueAsString(request))))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.id").isNotEmpty());
    }

    // ════════════════════════════════════════════════════════════════════
    // DELETE /{id}
    // ════════════════════════════════════════════════════════════════════

    @Test
    void deberia_Retornar204_Cuando_EliminacionExitosa() throws Exception {
        // GIVEN
        willDoNothing().given(service).eliminar(1L);

        // WHEN / THEN
        mockMvc.perform(conHeadersArsii(
                delete("/12345678-9/recurso/v1/{recurso}s/1")))
            .andExpect(status().isNoContent())
            .andExpect(content().string("")); // sin body en 204
    }

    @Test
    void deberia_Retornar404_Cuando_EliminarIdNoExiste() throws Exception {
        // GIVEN
        willThrow(new ResourceNotFoundException("{Recurso}", 999L))
            .given(service).eliminar(999L);

        // WHEN / THEN
        ResultActions result = mockMvc.perform(conHeadersArsii(
            delete("/12345678-9/recurso/v1/{recurso}s/999")));

        assertProblemDetail(result, 404);
    }
}
