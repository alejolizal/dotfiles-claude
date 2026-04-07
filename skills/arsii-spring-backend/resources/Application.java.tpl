package arsii.{dominio}.{appnamesinquiones};

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.openfeign.EnableFeignClients;
import org.springframework.scheduling.annotation.EnableAsync;

/**
 * Clase principal del microservicio {app-name}.
 * Dominio: {dominio} | ARSII Cloud SII
 */
@EnableAsync
@SpringBootApplication
@EnableFeignClients(basePackages = "arsii.{dominio}.{appnamesinquiones}.ms.repository")
public class Application {

    public static void main(String[] args) {
        SpringApplication.run(Application.class, args);
    }
}
