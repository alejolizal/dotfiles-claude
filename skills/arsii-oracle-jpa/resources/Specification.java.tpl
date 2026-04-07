package {paquete}.ms.repository.jpa.specification;

import {paquete}.ms.entity.{Nombre};
import {paquete}.ms.dto.request.{Nombre}FiltroRequest;
import jakarta.persistence.criteria.Predicate;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * Filtros dinámicos type-safe para {Nombre}.
 *
 * Patrón: cada método devuelve un Specification<T> que puede ser null
 * (Spring Data lo ignora si es null → filtro opcional automático).
 *
 * Uso en el service:
 *   Specification<{Nombre}> spec = {Nombre}Spec.build(request);
 *   Page<{Nombre}> resultado = repository.findAll(spec, pageable);
 */
public final class {Nombre}Spec {

    private {Nombre}Spec() {}

    // ─── Filtros individuales (composables) ──────────────────────────────

    public static Specification<{Nombre}> porCodigo(String codigo) {
        return (root, query, cb) ->
            StringUtils.hasText(codigo)
                ? cb.equal(root.get("codigo"), codigo)
                : null;
    }

    public static Specification<{Nombre}> porEstado({EstadoEnum} estado) {
        return (root, query, cb) ->
            estado != null
                ? cb.equal(root.get("estado"), estado)
                : null;
    }

    public static Specification<{Nombre}> nombreContiene(String texto) {
        return (root, query, cb) ->
            StringUtils.hasText(texto)
                ? cb.like(cb.lower(root.get("nombre")),
                          "%" + texto.toLowerCase() + "%")
                : null;
    }

    public static Specification<{Nombre}> creadoEntre(
            LocalDateTime desde, LocalDateTime hasta) {
        return (root, query, cb) -> {
            if (desde == null && hasta == null) return null;
            if (desde == null) return cb.lessThanOrEqualTo(root.get("fechaCreacion"), hasta);
            if (hasta == null) return cb.greaterThanOrEqualTo(root.get("fechaCreacion"), desde);
            return cb.between(root.get("fechaCreacion"), desde, hasta);
        };
    }

    // ─── Builder: construye la Specification desde un DTO de filtros ─────

    /**
     * Construye una Specification combinada a partir del request de filtros.
     * Cada filtro es opcional: si viene nulo/vacío, no se aplica.
     *
     * Uso:
     *   Specification<{Nombre}> spec = {Nombre}Spec.build(request);
     *   repository.findAll(spec, pageable);
     */
    public static Specification<{Nombre}> build({Nombre}FiltroRequest request) {
        return Specification
            .where(porCodigo(request.getCodigo()))
            .and(porEstado(request.getEstado()))
            .and(nombreContiene(request.getNombre()))
            .and(creadoEntre(request.getDesde(), request.getHasta()));
    }

    // ─── Alternativa: builder con lista de predicados ────────────────────
    // Útil cuando los filtros son muchos o muy dinámicos.

    public static Specification<{Nombre}> buildDinamico({Nombre}FiltroRequest request) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();

            if (StringUtils.hasText(request.getCodigo())) {
                predicates.add(cb.equal(root.get("codigo"), request.getCodigo()));
            }
            if (request.getEstado() != null) {
                predicates.add(cb.equal(root.get("estado"), request.getEstado()));
            }
            if (StringUtils.hasText(request.getNombre())) {
                predicates.add(cb.like(
                    cb.lower(root.get("nombre")),
                    "%" + request.getNombre().toLowerCase() + "%"
                ));
            }
            if (request.getDesde() != null) {
                predicates.add(cb.greaterThanOrEqualTo(
                    root.get("fechaCreacion"), request.getDesde()
                ));
            }
            if (request.getHasta() != null) {
                predicates.add(cb.lessThanOrEqualTo(
                    root.get("fechaCreacion"), request.getHasta()
                ));
            }

            return cb.and(predicates.toArray(new Predicate[0]));
        };
    }
}
