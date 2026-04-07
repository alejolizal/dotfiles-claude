package arsii.{dominio}.{appnamesinquiones}.ms.controller;

import arsii.{dominio}.{appnamesinquiones}.ms.dto.{Recurso}ResponseDto;
import arsii.{dominio}.{appnamesinquiones}.ms.service.{Recurso}Service;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;

/**
 * Controlador REST para el recurso {recurso}.
 * Patrón URL ARSII: /{rut}-{dv}/recurso/v1/{recurso}
 */
@Slf4j
@RestController
@RequiredArgsConstructor
@RequestMapping("{rut}-{dv}/recurso/v1/{recurso}")
public class {Recurso}Controller {

    private final {Recurso}Service {recurso}Service;

    /**
     * Obtiene {recurso} para el RUT indicado.
     *
     * @param rut       RUT sin dígito verificador
     * @param dv        Dígito verificador
     * @param traceId   ID de trazabilidad (inyectado por el Gateway)
     * @param userId    RUT del usuario autenticado
     * @param profiles  Perfiles del usuario autenticado (separados por coma)
     */
    @GetMapping
    public ResponseEntity<{Recurso}ResponseDto> get{Recurso}(
            @PathVariable String rut,
            @PathVariable String dv,
            @RequestHeader(value = "X-SII-REQUEST-TRACE-ID",      defaultValue = "") String traceId,
            @RequestHeader(value = "X-SII-SESSION-USER-ID",       defaultValue = "") String userId,
            @RequestHeader(value = "X-SII-SESSION-USER-PROFILES", defaultValue = "") String profiles,
            @RequestHeader(value = "X-SII-SESSION-USER-AUTH-TYPE",defaultValue = "") String authType
    ) {
        logTraceExtension(traceId, rut, dv);

        {Recurso}ResponseDto response = {recurso}Service.get{Recurso}(rut + "-" + dv);
        return ResponseEntity.ok(response);
    }

    // ─────────────────────────────────────────────────────────────
    // Trazabilidad ARSII: log.info() con JSON "arsii-extension"
    // ─────────────────────────────────────────────────────────────
    private void logTraceExtension(String traceId, String rut, String dv) {
        String fecha = LocalDateTime.now()
                .format(DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss"));

        String traceJson = String.format(
            "{\"idTrazabilidad\":\"%s\",\"fecha\":\"%s\",\"trazabilidad\":\"arsii-extension\"," +
            "\"extension\":{\"rut\":\"%s-%s\"}}",
            traceId, fecha, rut, dv
        );
        log.info(traceJson);
    }
}
