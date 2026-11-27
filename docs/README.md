# Base de Conocimiento — `jayelamosweb`

Este directorio constituye la **fuente de verdad arquitectónica, operativa y de requisitos** del proyecto **`jayelamosweb`** (blog personal estático de José Antonio Yélamos en `https://jayelamos.com/`).

En la arquitectura multi-agente del repositorio (`AGENTS.md`), **Archie**, **Terri**, **Cibie**, **Revie** e **Impro** consultan primero este índice antes de diseñar, modificar, analizar o auditar cualquier cambio en Infraestructura como Código (`iac/`).

---

## 1. Propósito y Alcance del Proyecto

- **Objetivo funcional**: Publicar un blog técnico personal ligero y de baja latencia generado estáticamente con **Hugo Extended** (`v0.139.3`) y **Dart Sass** (`v1.81.0`) usando el tema `friend-ng`.
- **Plataforma Cloud**: **AWS** (región primaria `eu-west-1` — Irlanda) mediante **AWS Amplify Hosting** (plataforma gestionada `WEB` con CDN CloudFront integrada).
- **Motor IaC**: Compatible con **OpenTofu / Terraform `>= 1.8.0, < 2.0.0`** y proveedor `hashicorp/aws ~> 5.81`.

---

## 2. Requisitos Clave (Funcionales y No Funcionales)

| ID | Categoría | Requisito | Estado Actual |
| :--- | :--- | :--- | :--- |
| **REQ-01** | Hosting Web | Servir contenido estático compilado desde `code/hugo/` bajo `https://jayelamos.com` y `https://www.jayelamos.com` con TLS gestionado. | Implementado (`aws_amplify_app`, `aws_amplify_domain_association`) |
| **REQ-02** | FinOps | Mantener coste operativo cercano a **$0/mes** evitando recursos con cuota fija innecesaria (NAT Gateways, KMS CMK obligatoria, Secrets Manager fijo o entornos preview automáticos). | Implementado (defaults orientados a Free Tier / coste cero) |
| **REQ-03** | Zero Trust & IAM | Aplicar mínimo privilegio estricto en roles IAM (`amplify_service` y OIDC opcional de GitHub Actions), exigiendo `aws:SecureTransport = "true"` y evitando credenciales AWS estáticas. | Implementado (`iac/modules/web/identity.tf`, `iac/main.tf`) |
| **REQ-04** | Endurecimiento Web | Inyectar cabeceras de seguridad HTTP (`HSTS`, `CSP`, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`) en todas las respuestas (`**/*`). | Implementado (`custom_headers` en `aws_amplify_app`) |
| **REQ-05** | Cadena de Suministro | Verificar sumas SHA-256 en la descarga de binarios durante el build de Amplify (`Hugo Extended` y `Dart Sass`) y cachear binarios entre despliegues. | Implementado (`build_spec` en `iac/modules/web/main.tf`) |
| **REQ-06** | Gobernanza FinOps | Etiquetar todos los recursos compatibles con las 6 etiquetas estándar (`Project`, `Environment`, `Owner`, `CostCenter`, `ManagedBy`, `WorkloadTier`) y ofrecer presupuesto mensual opcional (`aws_budgets_budget`). | Implementado (`iac/locals.tf`, `iac/main.tf`) |

---

## 3. Estructura del Repositorio

```text
jayelamosweb/
├── code/hugo/              # Sitio estático Hugo (contenido en español, tema friend-ng)
├── iac/                    # Raíz de Terraform / OpenTofu (proveedor, presupuesto, OIDC, locals)
│   └── modules/web/        # Submódulo reutilizable de AWS Amplify, IAM y CloudWatch Logs
├── docs/                   # Base de Conocimiento del proyecto (este directorio)
├── simple-app/             # Laboratorio aislado de Kubernetes (nginx); FUERA del flujo de Amplify
├── agents/                 # Definiciones de agentes IA (excluido de Git)
└── skills/                 # Reglas afirmativas de seguridad, redes y FinOps (excluido de Git)
```

> **Nota de Alcance (`simple-app/`)**: Los manifiestos Kubernetes en `simple-app/` (`deployment.yaml` y `service.yaml`) corresponden a ejemplos formativos aislados y **no forman parte** de la arquitectura productiva del blog en AWS Amplify.

---

## 4. Índice de Documentación Técnica

1. [**Arquitectura de Aplicación e Infraestructura (`architecture.md`)**](./architecture.md)
   - Diagrama de arquitectura extremo a extremo, pipeline de compilación Hugo en Amplify, configuración de dominio/TLS, topología modular IaC y gestión del estado (`tfstate`).
2. [**Seguridad Zero Trust, IAM y Cumplimiento (`security-and-compliance.md`)**](./security-and-compliance.md)
   - Modelo de identidad IAM (`amplify_service` y federación OIDC con GitHub Actions), gestión sin secretos estáticos, cabeceras HTTP, integridad SHA-256 en build y logs en CloudWatch.
3. [**Gobierno FinOps (~$0/mes), Etiquetado y Operación (`finops-and-operations.md`)**](./finops-and-operations.md)
   - Estándar de etiquetado, matriz por entorno (`dev` / `staging` / `prod`), decisiones de optimización de costes, alertas de AWS Budgets, variables/salidas y procedimientos operativos.
