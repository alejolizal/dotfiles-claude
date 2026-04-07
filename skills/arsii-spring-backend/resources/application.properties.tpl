# ═══════════════════════════════════════════════════════
# Microservicio: {app-name}-ms  |  ARSII Cloud SII
# Reemplazar {app-name}, {dominio}, {appnamesinquiones}
# ═══════════════════════════════════════════════════════

# Servidor
server.servlet.context-path=/{app-name}-ms
server.port=8080
spring.application.name={app-name}-ms

# ─── Feign ──────────────────────────────────────────────
feign.client.config.default.logger-level=headers
feign.httpclient.enabled=true

# ─── Logging ────────────────────────────────────────────
logging.level.arsii.{dominio}.{appnamesinquiones}.ms.config=INFO
logging.level.arsii.{dominio}.{appnamesinquiones}.ms.repository=INFO

# ─── Base de Datos (descomentar si aplica) ───────────────
# spring.datasource.url=jdbc:oracle:thin:@//{host}:{port}/{service}
# spring.datasource.username=${DB_USER}
# spring.datasource.password=${DB_PASS}
# spring.datasource.driver-class-name=oracle.jdbc.OracleDriver
# spring.jpa.database-platform=org.hibernate.dialect.OracleDialect
# spring.jpa.hibernate.ddl-auto=none
# spring.jpa.show-sql=false

# ─── URLs de otros microservicios (vía Feign) ────────────
# {otro-ms}.url=http://{otro-ms}-ms:8080/{otro-ms}-ms
