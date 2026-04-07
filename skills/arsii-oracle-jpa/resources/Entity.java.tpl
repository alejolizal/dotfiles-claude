package {paquete}.ms.entity;

import jakarta.persistence.*;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.*;

import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * Entidad JPA que mapea la tabla {NOMBRE_TABLA} en Oracle.
 *
 * Decisiones de diseño:
 *  - @Version para optimistic locking (evita lost update en concurrencia)
 *  - FetchType.LAZY en todas las relaciones (EAGER es una trampa de performance)
 *  - @PrePersist / @PreUpdate para timestamps automáticos
 *  - updatable=false en fechaCreacion para protegerla de actualizaciones
 */
@Entity
@Table(name = "{NOMBRE_TABLA}")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class {Nombre} implements Serializable {

    private static final long serialVersionUID = 1L;

    // ─── Clave primaria ─────────────────────────────────────────────────

    @Id
    @GeneratedValue(strategy = GenerationType.SEQUENCE,
                    generator = "{nombre}_seq")
    @SequenceGenerator(
        name           = "{nombre}_seq",
        sequenceName   = "{NOMBRE_TABLA}_SEQ",
        allocationSize = 1                          // Siempre 1 con secuencias Oracle compartidas
    )
    @Column(name = "{COL}_ID")
    private Long id;

    // ─── Campos de negocio ───────────────────────────────────────────────

    @NotNull
    @Size(max = 100)
    @Column(name = "{COL}_NOMBRE", nullable = false, length = 100)
    private String nombre;

    @Size(max = 500)
    @Column(name = "{COL}_DESCRIPCION", length = 500)
    private String descripcion;

    @Enumerated(EnumType.STRING)
    @Column(name = "{COL}_ESTADO", length = 20)
    private {EstadoEnum} estado;

    // ─── Optimistic locking ─────────────────────────────────────────────
    // Protege contra "lost update" en ambientes concurrentes.
    // JPA lanza OptimisticLockException si dos transacciones modifican el mismo registro.

    @Version
    @Column(name = "{COL}_VERSION")
    private Long version;

    // ─── Auditoría automática ────────────────────────────────────────────

    @Column(name = "{COL}_FECHA_CREACION", nullable = false, updatable = false)
    private LocalDateTime fechaCreacion;

    @Column(name = "{COL}_FECHA_UPDATE", nullable = false)
    private LocalDateTime fechaUpdate;

    // ─── Relación 1:N ───────────────────────────────────────────────────
    // LAZY siempre. Cargar hijos explícitamente solo cuando se necesiten.

    /*
    @OneToMany(
        mappedBy      = "{campoEnHijo}",
        cascade       = CascadeType.ALL,
        fetch         = FetchType.LAZY,
        orphanRemoval = true
    )
    @Builder.Default
    private List<{Hijo}> {hijos} = new ArrayList<>();
    */

    // ─── Relación N:1 ───────────────────────────────────────────────────

    /*
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "{COL}_PARENT_ID")
    private {Padre} {padre};
    */

    // ─── Ciclo de vida ───────────────────────────────────────────────────

    @PrePersist
    protected void onCreate() {
        LocalDateTime now = LocalDateTime.now();
        this.fechaCreacion = now;
        this.fechaUpdate   = now;
    }

    @PreUpdate
    protected void onUpdate() {
        this.fechaUpdate = LocalDateTime.now();
    }
}
