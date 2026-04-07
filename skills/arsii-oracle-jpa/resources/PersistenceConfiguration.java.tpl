package {paquete}.ms.config;

import com.zaxxer.hikari.HikariDataSource;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.jdbc.DataSourceProperties;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;
import org.springframework.orm.jpa.JpaTransactionManager;
import org.springframework.orm.jpa.LocalContainerEntityManagerFactoryBean;
import org.springframework.orm.jpa.vendor.HibernateJpaVendorAdapter;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.EnableTransactionManagement;

import javax.sql.DataSource;
import java.util.Map;

/**
 * Configuración explícita de datasource Oracle para ARSII Cloud.
 *
 * CUÁNDO CREAR ESTE ARCHIVO:
 *   - El ms necesita conectarse a DOS esquemas Oracle distintos.
 *   - Se deben separar entityManagers y transactionManagers por esquema.
 *
 * CUÁNDO NO CREARLO:
 *   - Un solo datasource: Spring Boot lo autoconfigura con application.properties.
 *     En ese caso, NO crear esta clase y usar solo spring.datasource.* en properties.
 *
 * ESTRUCTURA application.properties con dos datasources:
 *   spring.datasource.url=...          ← datasource primario
 *   spring.datasource-secondary.url=... ← datasource secundario
 */
@Configuration
@EnableTransactionManagement
@EnableJpaRepositories(
    basePackages            = "{paquete}.ms.repository.jpa",
    entityManagerFactoryRef = "primaryEntityManager",
    transactionManagerRef   = "primaryTransactionManager"
)
public class PersistenceConfiguration {

    // ═══════════════════════════════════════════════════════════════════
    // DATASOURCE PRIMARIO
    // ═══════════════════════════════════════════════════════════════════

    @Bean
    @Primary
    @ConfigurationProperties("spring.datasource")
    public DataSourceProperties primaryDataSourceProperties() {
        return new DataSourceProperties();
    }

    @Bean
    @Primary
    public DataSource primaryDataSource(
            @Qualifier("primaryDataSourceProperties") DataSourceProperties props) {
        return props.initializeDataSourceBuilder()
                    .type(HikariDataSource.class)
                    .build();
    }

    @Bean
    @Primary
    public LocalContainerEntityManagerFactoryBean primaryEntityManager(
            @Qualifier("primaryDataSource") DataSource dataSource) {

        var em = new LocalContainerEntityManagerFactoryBean();
        em.setDataSource(dataSource);
        em.setPackagesToScan("{paquete}.ms.entity");         // Entidades de este esquema

        var adapter = new HibernateJpaVendorAdapter();
        em.setJpaVendorAdapter(adapter);
        em.setJpaPropertyMap(hibernateProperties());

        return em;
    }

    @Bean
    @Primary
    public PlatformTransactionManager primaryTransactionManager(
            @Qualifier("primaryEntityManager")
            LocalContainerEntityManagerFactoryBean em) {
        var tm = new JpaTransactionManager();
        tm.setEntityManagerFactory(em.getObject());
        return tm;
    }

    // ═══════════════════════════════════════════════════════════════════
    // DATASOURCE SECUNDARIO (descomentar si aplica)
    // ═══════════════════════════════════════════════════════════════════

    /*
    @Bean
    @ConfigurationProperties("spring.datasource-secondary")
    public DataSourceProperties secondaryDataSourceProperties() {
        return new DataSourceProperties();
    }

    @Bean
    public DataSource secondaryDataSource(
            @Qualifier("secondaryDataSourceProperties") DataSourceProperties props) {
        return props.initializeDataSourceBuilder()
                    .type(HikariDataSource.class)
                    .build();
    }

    @Bean
    public LocalContainerEntityManagerFactoryBean secondaryEntityManager(
            @Qualifier("secondaryDataSource") DataSource dataSource) {
        var em = new LocalContainerEntityManagerFactoryBean();
        em.setDataSource(dataSource);
        em.setPackagesToScan("{paquete}.ms.entity.secondary");
        em.setJpaVendorAdapter(new HibernateJpaVendorAdapter());
        em.setJpaPropertyMap(hibernateProperties());
        return em;
    }

    @Bean
    public PlatformTransactionManager secondaryTransactionManager(
            @Qualifier("secondaryEntityManager")
            LocalContainerEntityManagerFactoryBean em) {
        var tm = new JpaTransactionManager();
        tm.setEntityManagerFactory(em.getObject());
        return tm;
    }
    */

    // ─── Propiedades Hibernate compartidas ──────────────────────────────

    private Map<String, Object> hibernateProperties() {
        return Map.of(
            "hibernate.hbm2ddl.auto",  "none",                              // Nunca modificar esquema
            "hibernate.dialect",       "org.hibernate.dialect.OracleDialect",
            "hibernate.show_sql",      "false",
            "hibernate.jdbc.batch_size", "20",
            "hibernate.order_inserts", "true",
            "hibernate.order_updates", "true"
        );
    }
}
