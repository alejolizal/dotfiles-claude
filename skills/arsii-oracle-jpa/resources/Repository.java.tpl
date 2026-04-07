package {paquete}.ms.repository.jpa;

import {paquete}.ms.entity.{Nombre};
import {paquete}.ms.entity.{Nombre}Projection;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

/**
 * Repository JPA para {Nombre}.
 *
 * Guía de uso por nivel de complejidad:
 *
 *   SIMPLE   → Derived queries (Spring Data genera el SQL automáticamente)
 *   MODERADO → @Query con JPQL (sobre entidades, portable entre DBs)
 *   ORACLE   → @Query nativeQuery=true + proyección de interfaz (funciones Oracle)
 *   COMPLEJO → NO usar aquí → ver {Nombre}JdbcRepository
 */
@Repository
public interface {Nombre}Repository
        extends JpaRepository<{Nombre}, Long>,
                JpaSpecificationExecutor<{Nombre}> {

    // ────────────────────────────────────────────────────────────────────
    // NIVEL 1: Derived Queries
    // Spring Data genera el SQL a partir del nombre del método.
    // Usar para búsquedas simples con 1-2 condiciones.
    // ────────────────────────────────────────────────────────────────────

    Optional<{Nombre}> findByCodigo(String codigo);

    boolean existsByCodigo(String codigo);

    List<{Nombre}> findByEstado({EstadoEnum} estado);

    List<{Nombre}> findByEstadoOrderByFechaCreacionDesc({EstadoEnum} estado);

    // ────────────────────────────────────────────────────────────────────
    // NIVEL 2: JPQL (@Query sobre entidades, no SQL)
    // Usar para joins moderados y condiciones más expresivas.
    // Ventaja: portable entre bases de datos.
    // ────────────────────────────────────────────────────────────────────

    @Query("""
        SELECT e FROM {Nombre} e
        WHERE e.estado = :estado
          AND e.fechaCreacion >= :desde
        ORDER BY e.fechaCreacion DESC
        """)
    List<{Nombre}> findActivosDesdeFecha(
        @Param("estado") {EstadoEnum} estado,
        @Param("desde")  LocalDateTime desde
    );

    // ── Proyección parcial: solo columnas necesarias (más eficiente) ────

    @Query("""
        SELECT e.id AS id, e.codigo AS codigo, e.nombre AS nombre
        FROM {Nombre} e
        WHERE e.estado = :estado
        """)
    List<{Nombre}Projection> findResumenByEstado(@Param("estado") {EstadoEnum} estado);

    // ── Paginación con JPQL ─────────────────────────────────────────────

    @Query("""
        SELECT e FROM {Nombre} e
        WHERE (:codigo IS NULL OR e.codigo = :codigo)
          AND (:estado IS NULL OR e.estado = :estado)
        """)
    Page<{Nombre}> buscar(
        @Param("codigo") String codigo,
        @Param("estado") {EstadoEnum} estado,
        Pageable pageable
    );

    // ────────────────────────────────────────────────────────────────────
    // NIVEL 3: Query nativa Oracle
    // Usar cuando se necesitan funciones Oracle específicas:
    // DECODE, SIGN, analíticas (ROW_NUMBER OVER, RANK), TO_DATE, SYSDATE, etc.
    // Mapear resultado a una proyección de interfaz (no a la entidad).
    // REGLA: toda query nativa paginada DEBE incluir countQuery.
    // ────────────────────────────────────────────────────────────────────

    @Query(
        value = """
            SELECT
                t.{COL}_CODIGO  AS codigo,
                t.{COL}_NOMBRE  AS nombre,
                DECODE(
                    SIGN(SYSDATE - t.{COL}_FECHA_VENCIMIENTO),
                    1,  'VENCIDO',
                    0,  'HOY',
                    -1, 'VIGENTE'
                )               AS estadoPlazo,
                ROW_NUMBER() OVER (
                    PARTITION BY t.{COL}_CATEGORIA
                    ORDER BY t.{COL}_MONTO DESC
                )               AS ranking
            FROM {NOMBRE_TABLA} t
            WHERE t.{COL}_ESTADO = :estado
              AND t.{COL}_FECHA >= TO_DATE(:fecha, 'YYYY-MM-DD')
            """,
        nativeQuery = true,
        countQuery  = """
            SELECT COUNT(1)
            FROM {NOMBRE_TABLA} t
            WHERE t.{COL}_ESTADO = :estado
              AND t.{COL}_FECHA >= TO_DATE(:fecha, 'YYYY-MM-DD')
            """
    )
    Page<{Nombre}OracleProjection> findConFuncionesOracle(
        @Param("estado") String estado,
        @Param("fecha")  String fecha,
        Pageable pageable
    );

    // ────────────────────────────────────────────────────────────────────
    // UPDATE / DELETE masivo (sin cargar entidades en memoria)
    // Más eficiente que findAll() + save() para operaciones bulk.
    // ────────────────────────────────────────────────────────────────────

    @Modifying
    @Query("""
        UPDATE {Nombre} e
        SET e.estado = :nuevoEstado, e.fechaUpdate = :ahora
        WHERE e.estado = :estadoActual
          AND e.fechaCreacion < :antes
        """)
    int actualizarEstadoBulk(
        @Param("nuevoEstado")  {EstadoEnum} nuevoEstado,
        @Param("estadoActual") {EstadoEnum} estadoActual,
        @Param("antes")        LocalDateTime antes,
        @Param("ahora")        LocalDateTime ahora
    );
}
