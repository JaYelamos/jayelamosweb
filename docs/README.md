# Base de Conocimiento — `jayelamosweb`

Este directorio constituye la **fuente de verdad arquitectónica, operativa y de requisitos** del proyecto **`jayelamosweb`** (blog personal estático de José Antonio Yélamos en `https://jayelamos.com/`).

En la arquitectura multi-agente del repositorio (`AGENTS.md`), **Archie**, **Terri**, **Cibie** y **Revie** consultan primero este índice antes de diseñar, modificar, analizar o auditar cualquier cambio en Infraestructura como Código (`iac/`).

---

## 1. Propósito y Alcance del Proyecto

- **Objetivo funcional**: Publicar un blog técnico personal ligero y de baja latencia generado estáticamente con **Hugo Extended** (`v0.139.3`) y **Dart Sass** (`v1.81.0`) usando el tema `friend-ng`.
- **Plataforma Cloud**: **AWS** (región primaria `eu-west-1` — Irlanda) mediante **AWS Amplify Hosting** (plataforma gestionada `WEB` con CDN CloudFront integrada).
- **Motor IaC**: **OpenTofu `>= 1.10.0, < 2.0.0`** (con bloqueo nativo `use_lockfile = true` y cifrado nativo `encryption`) y proveedor `hashicorp/aws ~> 5.81`.

---

## 2. Requisitos Clave (Funcionales y No Funcionales)

| ID | Categoría | Requisito | Estado Actual |
| :--- | :--- | :--- | :--- |
| **REQ-01** | Hosting Web | Servir contenido estático compilado desde `code/hugo/` bajo `https://jayelamos.com` y `https://www.jayelamos.com` con TLS gestionado (`certificate_settings`). | Implementado (`aws_amplify_app`, `aws_amplify_domain_association.custom_domain`) |
| **REQ-02** | FinOps | Mantener coste operativo cercano a **$0/mes** evitando recursos con cuota fija innecesaria (NAT Gateways, KMS CMK obligatoria, Secrets Manager fijo, WAF dedicado o entornos preview automáticos). | Implementado (defaults orientados a Free Tier / coste cero) |
| **REQ-03** | Zero Trust & IAM | Aplicar mínimo privilegio estricto en roles IAM (`amplify_service` acotado exactamente a `aws_cloudwatch_log_group.amplify.arn` y OIDC opcional de GitHub Actions), exigiendo `aws:SecureTransport = "true"` y evitando credenciales AWS estáticas. | Implementado (`iac/modules/web/identity.tf`, `iac/main.tf`) |
| **REQ-04** | Endurecimiento Web | Inyectar cabeceras de seguridad HTTP (`HSTS`, `CSP` sin `'unsafe-inline'` en `script-src` y con `form-action 'none'`, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`) en todas las respuestas (`**/*`). | Implementado (`custom_headers` en `aws_amplify_app`) |
| **REQ-05** | Cadena de Suministro | Descargar binarios exclusivamente sobre HTTPS TLS 1.2+ (`curl --proto '=https' --tlsv1.2 -fsSL`), verificar sumas SHA-256 de forma determinista y revalidar la caché mediante `.verified_sha256` en el build de Amplify. | Implementado (`build_spec` y `check "supply_chain_dart_sass_sha256"` en `iac/modules/web/main.tf`) |
| **REQ-06** | Gobernanza FinOps | Etiquetar todos los recursos compatibles con las 6 etiquetas estándar (`Project`, `Environment`, `Owner`, `CostCenter`, `ManagedBy`, `WorkloadTier`), validar presupuesto mensual (`aws_budgets_budget` + `check "cost_budget_requires_emails"`) y ofrecer cifrado nativo de estado (`iac/encryption.tf.example`). | Implementado (`iac/locals.tf`, `iac/main.tf`, `iac/encryption.tf.example`) |

---

## 3. Estructura del Repositorio

```text
jayelamosweb/
├── code/hugo/                    # Sitio estático Hugo (contenido en español, tema friend-ng)
├── iac/                          # Raíz OpenTofu >= 1.10.0 (proveedor, presupuesto, OIDC, checks, locals)
│   ├── backend.tf.example        # Plantilla opcional de estado remoto S3 cifrado con KMS y use_lockfile
│   ├── encryption.tf.example     # Plantilla opcional de cifrado nativo de estado (PBKDF2 / KMS, $0/mes)
│   └── modules/web/              # Submódulo reutilizable de AWS Amplify, IAM y CloudWatch Logs
├── docs/                         # Base de Conocimiento del proyecto (este directorio)
├── simple-app/                   # Laboratorio aislado de Kubernetes (nginx); FUERA del flujo de Amplify
├── .agents/ y agents/            # Reglas y definiciones de agentes IA (excluido de Git)
└── skills/                       # Reglas afirmativas de seguridad, redes y FinOps (excluido de Git)
```

> **Nota de Alcance (`simple-app/`)**: Los manifiestos Kubernetes en `simple-app/` (`deployment.yaml` y `service.yaml`) corresponden a ejemplos formativos aislados y **no forman parte** de la arquitectura productiva del blog en AWS Amplify.

---

## 4. Índice de Documentación Técnica

1. [**Arquitectura de Aplicación e Infraestructura (`architecture.md`)**](./architecture.md)
   - Diagrama de arquitectura extremo a extremo, pipeline de compilación Hugo en Amplify, configuración de dominio/TLS, topología modular IaC y gestión/cifrado del estado (`tfstate`).
2. [**Seguridad Zero Trust, IAM y Cumplimiento (`security-and-compliance.md`)**](./security-and-compliance.md)
   - Modelo de identidad IAM (`amplify_service` y federación OIDC con GitHub Actions), gestión sin secretos estáticos, cabeceras HTTP endurecidas, excepción FinOps de WAF, integridad SHA-256 en build y logs en CloudWatch.
3. [**Gobierno FinOps (~$0/mes), Etiquetado y Operación (`finops-and-operations.md`)**](./finops-and-operations.md)
   - Estándar de etiquetado, matriz por entorno (`dev` / `staging` / `prod`), decisiones de optimización de costes, alertas de AWS Budgets, variables/salidas y procedimientos operativos con OpenTofu `>= 1.10.0`.
