# ByD E2E — Tests con Cypress

## Conceptos

| Variable | Valores |
|----------|---------|
| `ctx` | `dev`, `qa`, `prd` |
| `target` | `devx`, `cerx`, ... |
| `ns` | `renta`, `iva`, `bbrr`, `arq`, ... |
| `name` | Nombre del test (ej: `test-recaptcha`) |
| `type` | `cypress` |

---

## Definir el Test

Archivo: `byd-{ctx}-test/{target}/conf/test/{ns}/test-spec.yaml`

```yaml
test-recaptcha:
  type: cypress
  buildType: BYD_Test_e2e
  apps:
    mi-app-ms:
      versionUrl: http://test-devx.sii.cl/test/arq/mi-app-ms/version.txt
    mi-app-ui:
      versionUrl: https://pullinquedesa04.sii.cl/mi-app/version.txt
```

> `versionUrl` valida disponibilidad de la app y registra su versión antes de ejecutar.

---

## Estructura de Archivos del Test

```
byd-{ctx}-test/{target}/conf/test/{ns}/{name}/
├── cypress/
│   ├── e2e/
│   │   └── main/
│   │       └── spec.cy.js      ← único spec ejecutado
│   └── fixtures/
│       └── data.json           ← datos de prueba (fixtures)
```

### spec.cy.js — Estructura base

```javascript
describe('TestSuite', () => {
    let data;
    const info = (m) => cy.task('info', { msg: m });

    before(() => {
        cy.fixture('data').then((d) => { data = d; });
    });

    it('TestCase1', () => {
        info('TestCase1 BGN');
        info(data.message + ' 1');
        info('TestCase1 END');
    });

    it('TestCase2', () => {
        info('TestCase2 BGN');
        info(data.message + ' 2');
        info('TestCase2 END');
    });
});
```

### data.json — Fixtures

```json
{
    "message": "Hola Mundo"
}
```

---

## Ejecutar en TeamCity

URL: `https://pomerape010.sii.cl/buildConfiguration/BYD_Test_e2e`

Parámetros requeridos al lanzar el build:
- `ns` — namespace del test
- `name` — nombre del test
- `target` — ambiente destino

El resultado aparece en el status del build con el estado de cada test ejecutado.
