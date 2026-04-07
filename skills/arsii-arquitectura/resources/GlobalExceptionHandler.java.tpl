package {paquete}.ms.exception;

import jakarta.validation.ConstraintViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;

import java.net.URI;
import java.time.Instant;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * Manejo centralizado de errores siguiendo RFC 9457 (Problem Details for HTTP APIs).
 * Spring Boot 3 soporta ProblemDetail de forma nativa.
 *
 * Reglas:
 *  - Nunca retornar 200 OK con un error en el body.
 *  - Nunca retornar 500 para errores de negocio controlados.
 *  - El controller NO tiene try-catch — delega todo aquí.
 */
@RestControllerAdvice
public class GlobalExceptionHandler {

    private static final String BASE_TYPE = "https://api.sii.cl/errors/";

    // ─── Errores de negocio ───────────────────────────────────────────────

    @ExceptionHandler(ResourceNotFoundException.class)
    public ProblemDetail handleNotFound(ResourceNotFoundException ex, WebRequest request) {
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(
            HttpStatus.NOT_FOUND, ex.getMessage()
        );
        problem.setType(URI.create(BASE_TYPE + "recurso-no-encontrado"));
        problem.setTitle("Recurso no encontrado");
        problem.setProperty("timestamp", Instant.now());
        problem.setInstance(URI.create(request.getDescription(false).replace("uri=", "")));
        return problem;
    }

    @ExceptionHandler(ConflictException.class)
    public ProblemDetail handleConflict(ConflictException ex, WebRequest request) {
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(
            HttpStatus.CONFLICT, ex.getMessage()
        );
        problem.setType(URI.create(BASE_TYPE + "conflicto"));
        problem.setTitle("Conflicto de datos");
        problem.setProperty("timestamp", Instant.now());
        problem.setInstance(URI.create(request.getDescription(false).replace("uri=", "")));
        return problem;
    }

    @ExceptionHandler(BusinessRuleException.class)
    public ProblemDetail handleBusinessRule(BusinessRuleException ex, WebRequest request) {
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(
            HttpStatus.UNPROCESSABLE_ENTITY, ex.getMessage()
        );
        problem.setType(URI.create(BASE_TYPE + "regla-de-negocio"));
        problem.setTitle("Regla de negocio no cumplida");
        problem.setProperty("timestamp", Instant.now());
        problem.setInstance(URI.create(request.getDescription(false).replace("uri=", "")));
        return problem;
    }

    // ─── Errores de validación (@Valid en controller) ─────────────────────

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ProblemDetail handleValidation(MethodArgumentNotValidException ex,
                                          WebRequest request) {
        Map<String, String> errores = ex.getBindingResult()
            .getFieldErrors()
            .stream()
            .collect(Collectors.toMap(
                f -> f.getField(),
                f -> f.getDefaultMessage() != null ? f.getDefaultMessage() : "valor inválido",
                (existing, replacement) -> existing
            ));

        ProblemDetail problem = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_REQUEST, "La solicitud contiene campos inválidos"
        );
        problem.setType(URI.create(BASE_TYPE + "validacion"));
        problem.setTitle("Error de validación");
        problem.setProperty("timestamp", Instant.now());
        problem.setProperty("campos", errores);
        problem.setInstance(URI.create(request.getDescription(false).replace("uri=", "")));
        return problem;
    }

    @ExceptionHandler(ConstraintViolationException.class)
    public ProblemDetail handleConstraintViolation(ConstraintViolationException ex,
                                                    WebRequest request) {
        Map<String, String> errores = ex.getConstraintViolations()
            .stream()
            .collect(Collectors.toMap(
                v -> v.getPropertyPath().toString(),
                v -> v.getMessage(),
                (existing, replacement) -> existing
            ));

        ProblemDetail problem = ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_REQUEST, "Parámetros de la solicitud inválidos"
        );
        problem.setType(URI.create(BASE_TYPE + "validacion"));
        problem.setTitle("Error de validación");
        problem.setProperty("timestamp", Instant.now());
        problem.setProperty("campos", errores);
        problem.setInstance(URI.create(request.getDescription(false).replace("uri=", "")));
        return problem;
    }

    // ─── Error genérico (último recurso) ─────────────────────────────────
    // Solo debe activarse para errores inesperados (bugs, fallas de infraestructura).
    // Si este handler se activa frecuentemente, hay excepciones de negocio sin capturar.

    @ExceptionHandler(Exception.class)
    public ProblemDetail handleGeneric(Exception ex, WebRequest request) {
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(
            HttpStatus.INTERNAL_SERVER_ERROR,
            "Error interno. Por favor reintente más tarde."
        );
        problem.setType(URI.create(BASE_TYPE + "error-interno"));
        problem.setTitle("Error interno del servidor");
        problem.setProperty("timestamp", Instant.now());
        problem.setInstance(URI.create(request.getDescription(false).replace("uri=", "")));
        // El detalle real del error va al log, no al cliente (seguridad)
        return problem;
    }
}
