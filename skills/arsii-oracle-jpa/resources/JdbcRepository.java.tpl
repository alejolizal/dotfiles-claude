package {paquete}.ms.repository.jdbc;

import {paquete}.ms.dto.response.{Nombre}ReporteDto;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

/**
 * Repository JDBC para queries Oracle complejas.
 *
 * CUÁNDO USAR ESTE ARCHIVO en lugar del JpaRepository:
 *  ✔ Reportes con múltiples JOINs y agregaciones (SUM, COUNT, AVG por grupo)
 *  ✔ Funciones analíticas: RANK(), ROW_NUMBER() OVER(PARTITION BY ...)
 *  ✔ Lógica condicional Oracle: DECODE, CASE con SIGN/SYSDATE
 *  ✔ Consultas jerárquicas: CONNECT BY PRIOR
 *  ✔ El resultado NO mapea a una entidad JPA (son DTOs con datos agregados)
 *  ✔ Performance crítica: evitar el overhead de Hibernate en lecturas masivas
 *
 * SEGURIDAD: siempre usar :parametro — nunca concatenar strings en el SQL.
 */
@Repository
@RequiredArgsConstructor
public class {Nombre}JdbcRepository {

    private final NamedParameterJdbcTemplate jdbc;

    // ────────────────────────────────────────────────────────────────────
    // Ejemplo 1: Reporte con funciones analíticas Oracle
    // ────────────────────────────────────────────────────────────────────

    /**
     * Reporte por categoría con ranking y estado de plazo calculados en Oracle.
     * JPQL no puede expresar ROW_NUMBER() OVER ni DECODE — por eso usamos JDBC.
     */
    public List<{Nombre}ReporteDto> reportePorCategoria(String categoria, LocalDate desde) {

        String sql = """
            SELECT
                t.{COL}_CODIGO                          AS codigo,
                t.{COL}_NOMBRE                          AS nombre,
                t.{COL}_CATEGORIA                       AS categoria,
                SUM(t.{COL}_MONTO)                      AS montoTotal,
                COUNT(t.{COL}_ID)                       AS cantidad,
                RANK() OVER (
                    PARTITION BY t.{COL}_CATEGORIA
                    ORDER BY SUM(t.{COL}_MONTO) DESC
                )                                       AS ranking,
                DECODE(
                    SIGN(SYSDATE - MAX(t.{COL}_FECHA_VENCIMIENTO)),
                    1,  'VENCIDO',
                    0,  'VENCE_HOY',
                   -1,  'VIGENTE',
                        'SIN_FECHA'
                )                                       AS estadoPlazo
            FROM {NOMBRE_TABLA} t
            WHERE t.{COL}_CATEGORIA = :categoria
              AND t.{COL}_FECHA     >= :desde
            GROUP BY
                t.{COL}_CODIGO,
                t.{COL}_NOMBRE,
                t.{COL}_CATEGORIA
            ORDER BY montoTotal DESC
            """;

        MapSqlParameterSource params = new MapSqlParameterSource()
            .addValue("categoria", categoria)
            .addValue("desde",     desde);

        return jdbc.query(sql, params, (rs, rowNum) ->
            {Nombre}ReporteDto.builder()
                .codigo(rs.getString("codigo"))
                .nombre(rs.getString("nombre"))
                .categoria(rs.getString("categoria"))
                .montoTotal(rs.getBigDecimal("montoTotal"))
                .cantidad(rs.getInt("cantidad"))
                .ranking(rs.getInt("ranking"))
                .estadoPlazo(rs.getString("estadoPlazo"))
                .build()
        );
    }

    // ────────────────────────────────────────────────────────────────────
    // Ejemplo 2: Paginación manual con ROWNUM (Oracle 11g/12c)
    // Usar cuando se necesita paginar en queries que JPA no puede paginar
    // eficientemente (por ejemplo, con DISTINCT o funciones analíticas).
    // Oracle 12c+ soporta también: OFFSET :offset ROWS FETCH NEXT :limit ROWS ONLY
    // ────────────────────────────────────────────────────────────────────

    public List<{Nombre}ReporteDto> buscarPaginado(String estado, int pagina, int tamano) {
        int inicio = pagina * tamano;
        int fin    = inicio + tamano;

        String sql = """
            SELECT * FROM (
                SELECT inner_q.*, ROWNUM rn FROM (
                    SELECT
                        t.{COL}_CODIGO AS codigo,
                        t.{COL}_NOMBRE AS nombre
                    FROM {NOMBRE_TABLA} t
                    WHERE t.{COL}_ESTADO = :estado
                    ORDER BY t.{COL}_FECHA_CREACION DESC
                ) inner_q
                WHERE ROWNUM <= :fin
            )
            WHERE rn > :inicio
            """;

        MapSqlParameterSource params = new MapSqlParameterSource()
            .addValue("estado", estado)
            .addValue("inicio", inicio)
            .addValue("fin",    fin);

        return jdbc.query(sql, params, (rs, rowNum) ->
            {Nombre}ReporteDto.builder()
                .codigo(rs.getString("codigo"))
                .nombre(rs.getString("nombre"))
                .build()
        );
    }

    // ────────────────────────────────────────────────────────────────────
    // Ejemplo 3: Query con único resultado opcional
    // ────────────────────────────────────────────────────────────────────

    public Optional<{Nombre}ReporteDto> findResumenByCodigo(String codigo) {

        String sql = """
            SELECT
                t.{COL}_CODIGO  AS codigo,
                t.{COL}_NOMBRE  AS nombre,
                COUNT(h.{COL_HIJO}_ID) AS totalHijos
            FROM {NOMBRE_TABLA} t
            LEFT JOIN {NOMBRE_TABLA_HIJO} h ON h.{COL}_ID = t.{COL}_ID
            WHERE t.{COL}_CODIGO = :codigo
            GROUP BY t.{COL}_CODIGO, t.{COL}_NOMBRE
            """;

        MapSqlParameterSource params = new MapSqlParameterSource()
            .addValue("codigo", codigo);

        return jdbc.query(sql, params, (rs, rowNum) ->
            {Nombre}ReporteDto.builder()
                .codigo(rs.getString("codigo"))
                .nombre(rs.getString("nombre"))
                .build()
        ).stream().findFirst();
    }

    // ────────────────────────────────────────────────────────────────────
    // Ejemplo 4: Query jerárquica Oracle (CONNECT BY PRIOR)
    // Solo Oracle soporta esto nativo — imposible con JPQL.
    // ────────────────────────────────────────────────────────────────────

    public List<{Nombre}ReporteDto> findJerarquia(Long raizId) {

        String sql = """
            SELECT
                t.{COL}_ID     AS id,
                t.{COL}_NOMBRE AS nombre,
                LEVEL          AS nivel,
                SYS_CONNECT_BY_PATH(t.{COL}_NOMBRE, ' > ') AS ruta
            FROM {NOMBRE_TABLA} t
            START WITH t.{COL}_ID    = :raizId
            CONNECT BY PRIOR t.{COL}_ID = t.{COL}_PARENT_ID
            ORDER SIBLINGS BY t.{COL}_NOMBRE
            """;

        MapSqlParameterSource params = new MapSqlParameterSource()
            .addValue("raizId", raizId);

        return jdbc.query(sql, params, (rs, rowNum) ->
            {Nombre}ReporteDto.builder()
                .codigo(rs.getString("nombre"))
                .nombre(rs.getString("ruta"))
                .build()
        );
    }
}
