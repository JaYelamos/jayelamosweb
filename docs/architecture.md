# Arquitectura de Aplicación e Infraestructura AWS

## 1. Visión General y Diagrama de Arquitectura

`jayelamosweb` sigue una arquitectura **100% serverless y estática** sobre **AWS Amplify Hosting** en la región **`eu-west-1`**. No requiere VPC propia, instancias EC2, contenedores ni bases de datos, minimizando simultáneamente la superficie de ataque y el coste mensual.

```mermaid
flowchart LR
    subgraph GitHub["GitHub (JaYelamos/jayelamosweb)"]
        Repo["Rama main\ncode/hugo/"]
        GHA["GitHub Actions\n(Opcional vía OIDC)"]
    end

    subgraph AWS["AWS Account (eu-west-1)"]
        OIDC["IAM OIDC Provider + Role\ngithub_actions_ci (opcional)"]
        subgraph Amplify["AWS Amplify Hosting (module.web)"]
            App["aws_amplify_app\njayelamosweb"]
            Build["Entorno de Build\nHugo 0.139.3 + Dart Sass 1.81.0\nVerificación SHA-256 + Caché"]
            CDN["Hosting Estático & CDN\nCabeceras HTTP + 404.html"]
            Domain["Dominio Personalizado\njayelamos.com + www\nTLS AMPLIFY_MANAGED"]
        end
        IAMRole["IAM Service Role\namplify_service"]
        CW["CloudWatch Log Group\n/aws/amplify/jayelamosweb\n(Retención 14 días)"]
        SM["Secrets Manager\n(Opcional: GitHub Token)"]
        Budget["AWS Budgets\nLímite $5.0/mes (opcional)"]
    end

    Users(["Visitantes HTTPS"]) -->|TLS 1.2/1.3| Domain --> CDN
    Repo -->|GitHub App / Webhook| App
    GHA -.->|AssumeRoleWithWebIdentity| OIDC -.->|StartJob / GetJob| App
    App --> Build --> CDN
    App -->|AssumeRole| IAMRole
    IAMRole -->|PutLogEvents (TLS)| CW
    IAMRole -.->|GetSecretValue (opcional)| SM
```

---

## 2. Capa de Aplicación Estática (`code/hugo/`)

- **Generador**: **Hugo Extended** (`0.139.3` por defecto) junto con **Dart Sass Embedded** (`1.81.0`) para transpilar SCSS del tema.
- **Configuración (`code/hugo/hugo.toml`)**:
  - `baseURL = 'https://jayelamos.com/'`
  - `languageCode = 'es'`
  - `theme = 'friend-ng'`
  - Navegación principal hacia `/posts` y páginas estáticas (`about.md`, `utils.md`).
- **Directorio de salida**: `code/hugo/public`.

---

## 3. Capa de Hosting y Compilación (`iac/modules/web/`)

### 3.1 Aplicación AWS Amplify (`aws_amplify_app.amplifyapp`)
- **Plataforma**: `WEB` (valor por defecto del proveedor para sitios estáticos puros).
- **Control estricto de ramas**:
  - `enable_auto_branch_creation = false`
  - `enable_branch_auto_deletion = false`
- **Pipeline de compilación (`build_spec` v1)**:
  - **Variables de build**: `HUGO_VERSION`, `DART_SASS_VERSION`, `HUGO_SHA256`, `DART_SASS_SHA256`, `TZ = "Europe/Madrid"`, `HUGO_CACHEDIR = "${PWD}/.hugo"` y `BIN_CACHEDIR = "${PWD}/.bin-cache"`.
  - **Fase `preBuild`** (`set -euo pipefail`):
    1. Crea directorios locales (`~/.local/bin`, `~/.local/dart-sass`) y de caché.
    2. Descarga e instala `dart-sass` si no existe en `${BIN_CACHEDIR}`, validando `DART_SASS_SHA256` cuando se especifica.
    3. Descarga e instala `hugo_extended` si no existe en `${BIN_CACHEDIR}`, verificando **siempre** el hash contra el archivo oficial `hugo_<version>_checksums.txt` (y adicionalmente contra `HUGO_SHA256` si se define).
    4. Exporta `PATH`, registra versiones exactas en logs y ajusta `git config --add core.quotepath false` para rutas con caracteres UTF-8 en español.
  - **Fase `build`** (`set -euo pipefail`):
    - Ejecuta `cd code/hugo/` y compila con `hugo --gc --minify`.
  - **Artefactos y Caché**:
    - Publica `**/*` desde `baseDirectory: code/hugo/public`.
    - Persiste en caché `${HUGO_CACHEDIR}/**/*` y `${BIN_CACHEDIR}/**/*` para acelerar despliegues sucesivos y ahorrar minutos de build.
- **Enrutamiento y errores (`custom_rule`)**:
  - Regla `source = "/<*>"` con `status = "404"` hacia `target = "/404.html"`, sirviendo la página 404 estática generada por Hugo sin redirigir rutas válidas existentes.

### 3.2 Rama Productiva (`aws_amplify_branch.main`)
- Vinculada a `var.branch_name` (`main` por defecto) con `framework = "Web"`.
- `stage` gobernado por entorno desde `iac/locals.tf` (`PRODUCTION` en `prod`, `BETA` en `staging`, `DEVELOPMENT` en `dev`).
- `enable_auto_build = true` y `enable_pull_request_preview = false`.

### 3.3 Dominio Personalizado y TLS (`aws_amplify_domain_association.customDomain`)
- **Dominio base**: `jayelamos.com` (`var.domain_name`), con `wait_for_verification = false` por defecto para no bloquear `terraform apply` durante propagaciones DNS iniciales.
- **Subdominios publicados hacia `main`**:
  - Raíz (`prefix = ""` → `https://jayelamos.com`)
  - Subdominio `www` (`prefix = "www"` → `https://www.jayelamos.com`)
- **Certificado TLS**:
  - Por defecto emplea certificado gratuito gestionado y renovado automáticamente por AWS Amplify (`AMPLIFY_MANAGED`).
  - Soporta cambio dinámico a `type = "CUSTOM"` si se proporciona `var.custom_certificate_arn` (requiere certificado ACM emitido en `us-east-1`).

---

## 4. Diseño Modular de Terraform / OpenTofu (`iac/`)

| Ruta | Responsabilidad |
| :--- | :--- |
| `iac/versions.tf` | Fija `required_version = ">= 1.8.0, < 2.0.0"` y `hashicorp/aws ~> 5.81`. |
| `iac/locals.tf` | Define las 6 etiquetas FinOps (`local.common_tags`), el mapa por entorno (`local.environment_config`) y el cálculo sanitizado del sujeto OIDC (`local.github_oidc_subject`). |
| `iac/main.tf` | Configura `provider "aws"` con `default_tags`, instancia `module "web"`, el presupuesto opcional `aws_budgets_budget.monthly_cost` y la federación OIDC opcional para GitHub Actions. |
| `iac/variables.tf` / `outputs.tf` | Interfaz pública tipada con bloques `validation` en todas las variables y reexportación de salidas clave. |
| `iac/modules/web/` | Encapsula `aws_amplify_app`, `aws_amplify_branch`, `aws_amplify_domain_association`, `aws_cloudwatch_log_group` y el rol IAM `amplify_service` con su política inline de mínimo privilegio. |

---

## 5. Estrategia de Gestión de Estado (`tfstate`)

1. **Modo actual (Local)**:
   - El estado reside localmente en `iac/terraform.tfstate` (excluido estrictamente en `.gitignore` junto con `*.tfvars`).
   - Minimiza costes a $0 absoluto para operación unipersonal.
2. **Ruta de migración a Estado Remoto Seguro (`iac/backend.tf.example`)**:
   - Plantilla preparada para migrar con `tofu init -migrate-state` / `terraform init -migrate-state` hacia Amazon S3 (`eu-west-1`):
     - `encrypt = true` + cifrado con KMS CMK (`kms_key_id`).
     - Bloqueo nativo de estado mediante `use_lockfile = true` (sin requerir tabla DynamoDB adicional).
     - Bucket con versionado activo y bloqueo completo de acceso público (`aws_s3_bucket_public_access_block`).
