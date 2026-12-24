# platform-infrastructure

Infraestructura de Azure por ambiente con **Terragrunt**, y los pipelines que la despliegan. Los recursos se definen con los módulos de [`platform-terraform-modules`](https://github.com/cvch29/platform-terraform-modules).

Login de GitHub Actions a Azure con OIDC (identidades, federated credentials, configuración manual paso a paso, errores frecuentes y opciones con custom properties): [docs/oidc-github-actions.md](docs/oidc-github-actions.md).

```
root.hcl                                      state, provider y variables comunes
stacks/<stack>/                               qué se crea (Terraform)
stacks/<stack>/unit.hcl                       de qué otros stacks depende y qué recibe de ellos
environments/<ambiente>/env.hcl               región, organización y etiquetas
environments/<ambiente>/terraform.tfvars      valores de todos los stacks del ambiente, un bloque por stack
catalog/                                      tribus y sus squads, permisos por dominio y datos de la org de GitHub (stack tribus)
environments/<ambiente>/<stack>/terragrunt.hcl qué stack es y lo que recibe de otros stacks; si existe, el stack se despliega en ese ambiente
policy/                                       políticas OPA sobre cada plan
scripts/                                      bootstrap, lockfiles y selección de stacks
```

Los valores fijos de cada ambiente van en `environments/<ambiente>/terraform.tfvars`, en un bloque con el nombre de la carpeta del stack (`aks = { sku_tier = "Free" ... }`, `key-vault-backend = { ... }`). `root.hcl` lo lee con `read_tfvars_file` y le pasa a cada stack solo su bloque. Van agrupados porque dos stacks pueden usar la misma variable con valores distintos (`key_vault_name` en `key-vault-backend` y `key-vault-mobile`). En `inputs` de `terragrunt.hcl` queda solo lo que sale de otro stack (`dependency.*`). Una variable va en uno de los dos, nunca partida: si está en ambos, gana `terragrunt.hcl`. Un cambio en el tfvars planifica todos los stacks de ese ambiente; los que no cambian salen sin cambios. Por eso `role_assignments` de `key-vault-backend` en dev y qa sigue en `terragrunt.hcl` (la asignación `ci` usa la identidad de `shared/identities`) y `scopes` de `shared/identities` también.

La capa sale de las dependencias: cada una se aplica cuando terminó la anterior.

| Capa | Stack | Crea | Ambientes |
|---|---|---|---|
| 1 | `foundation` | VNet, subnets, DNS privado, Log Analytics, App Insights, presupuesto | dev, qa, prod, tools |
| 1 | `registry` | ACR | shared |
| 2 | `key-vault-backend` | `kv-ncd-backend-<env>` (`prd` en prod) con private endpoint: secretos de microservicios y Functions; en dev y qa, *Key Vault Secrets User* para la identidad `ci` de shared | dev, qa, prod |
| 2 | `key-vault-mobile` | `kv-ncd-mobile-<env>` (`prd` en prod) con private endpoint: secretos de Android, iOS y Firebase | dev, qa, prod |
| 2 | `aks` | `aks-platform-<env>` en `rg-aks-<env>` | dev, qa, prod, tools |
| 2 | `apim` | `apim-<org>-<env>` en `rg-apim` | dev, qa, prod |
| 1 | `functions` | Plan de Functions en `rg-func-<env>` (cada Function App la crea `platform-selfservice`) | dev, qa, prod |
| 2 | `data` | PostgreSQL y Service Bus; desactivados (ver `data/terragrunt.hcl`) | dev, qa, prod |
| 3 (2 en shared) | `identities` | Identidades de los pipelines, con roles mínimos | shared, dev, qa, prod |
| 3 | `workload-identities` | Una identidad por microservicio (`id-wl-<servicio>-<env>`) con federated credential al OIDC del AKS (`system:serviceaccount:<namespace>:<servicio>`) y *Key Vault Secrets User* sobre el Key Vault de backend del ambiente, o solo sobre los secretos de `key_vault_secrets` | dev, qa, prod |
| 3 | `tribus` | Un Key Vault por tribu (`kv-ncd-<tribu>-<env>`) y una identidad por tribu + squad + dominio (`id-gh-<tribu>-<squad>-<dominio>-<env>`) para GitHub Actions, en `rg-tribus-<env>` (ver [Identidades de GitHub por tribu](#identidades-de-github-por-tribu)) | dev, qa, prod |

## Desplegar

1. **PR**: planifica los stacks afectados en cada ambiente, con una identidad de solo lectura. El plan queda en el resumen de la ejecución y, con Infracost, un comentario muestra el costo mensual. Las políticas bloquean, entre otras cosas, borrar o recrear AKS, bases de datos, Key Vault o la VNet.
   Controles: formato, validate, TFLint y Trivy sobre el código; políticas OPA, Checkov e Infracost sobre cada plan. Las excepciones de Checkov y su motivo están en `.checkov.yaml`.
2. **Merge a `main`**: un cambio en `environments/<ambiente>/**` dispara solo `infra-<ambiente>` (los stacks afectados de ese ambiente). Un cambio en `stacks/**`, `root.hcl` o `policy/**` afecta a varios ambientes y lo aplica `infra-all` en orden `shared → dev → qa → prod` (`tools` después de `shared`). Cada apply espera la aprobación de `infra-<ambiente>`.
3. **Manual**: Actions → `infra-shared`, `infra-dev`, `infra-qa`, `infra-prod` o `infra-tools`, con un stack (o `all`) y `plan` o `apply`. Todos usan `infra-pipeline.yml`, y dos ejecuciones del mismo ambiente no corren a la vez.

Antes de aplicar se vuelve a planificar: si el resultado no es el mismo que se revisó, no se aplica y hay que relanzar. `drift-<ambiente>` (`drift-shared`, `drift-tools`, `drift-dev`, `drift-qa`, `drift-prod`) compara Azure con el código de ese ambiente cada día laborable, escalonados cada 10 minutos desde las 10:00 UTC, y avisa por Teams; también se lanzan a mano eligiendo el stack. No hay `destroy` en los pipelines.

## Puesta en marcha

1. Tener `platform-terraform-modules` en `main` (los stacks lo usan con `?ref=main` hasta que haya tags).
2. Reemplazar los valores de ejemplo en `environments/`: `miorg`, correos, rangos de red y los IDs de grupo `00000000-…`.
3. Crear la Storage Account del state (una, sin llaves) y, por ambiente, ejecutar como Owner de la suscripción:

   ```bash
   scripts/bootstrap.sh --env dev --subscription <id> --org cvch29 \
     --state-account <cuenta> --state-subscription <id>          # muestra los comandos
   scripts/bootstrap.sh …  --apply                               # los ejecuta
   ```

   Si el token OIDC de GitHub trae los IDs del owner y del repo en el subject (`repo:cvch29@<id>/platform-infrastructure@<id>:…`, se ve en el log de Azure login), pasa ese prefijo con `--repo-subject 'repo:cvch29@<id>/platform-infrastructure@<id>'`.

   Empezar por `shared`, porque los demás leen su state. Si el ACR está en otra suscripción, la identidad `id-infra-apply-<env>` necesita además poder asignar `AcrPull` sobre él.
4. Configurar GitHub en este repositorio:

   | Tipo | Nombre |
   |---|---|
   | environments | `infra-<ambiente>-plan` (sin aprobación) e `infra-<ambiente>` (con reviewers y limitado a la rama `main`) |
   | secrets de cada environment | `AZURE_CLIENT_ID` y `AZURE_SUBSCRIPTION_ID` (los imprime el bootstrap), `AZURE_TENANT_ID`; con service principal, también `AZURE_CLIENT_SECRET` y la variable `AZURE_AUTH_TYPE` = `service-principal` (vacía = OIDC) |
   | variables | `TFSTATE_RESOURCE_GROUP`, `TFSTATE_STORAGE_ACCOUNT`, `PLATFORM_APP_CLIENT_ID`; opcionales `RUNNER_INFRA` (runner propio, ej. `arc-infra`) e `INFRA_MAX_MONTHLY_INCREASE` (USD: un PR que sume más falla) |
   | secrets | `PLATFORM_APP_PRIVATE_KEY`; opcionales `INFRACOST_API_KEY` y `TEAMS_WEBHOOK_URL` |
   | protección de `main` | check requerido `PR gate` y CODEOWNERS |

   La GitHub App de plataforma necesita `contents: read` en `platform-terraform-modules`.
5. Lanzar `infra-shared`, `infra-dev`, `infra-qa`, `infra-prod` e `infra-tools` (en ese orden) con `stack: all` y `command: apply`. En el PR y con `command: plan`, lo que aún no existe se planifica con valores simulados (`stacks/mocks.hcl`); el apply nunca los usa, por eso la primera vez cada capa debe aplicarse antes de que la siguiente pueda planificarse con datos reales.
6. Después de AKS, instalar Argo CD y las herramientas con platform-workflows → Actions → `platform-tools-bootstrap` (`environment`). Tras `identities`, copiar los client ID a `AZURE_CLIENT_ID_{CI,DEV,QA}` y al environment `prod` de los servicios, y los IDs de las identidades a `SELFSERVICE_AZURE_IDENTITIES`. Tras `workload-identities`, copiar cada client ID (`client_ids`) a `platform.keyVault.clientId` en `platform-gitops-aks/envs/<ambiente>/<servicio>/values.yaml`, junto con `platform.keyVault.name` (output `name` de `key-vault-backend`) y `tenantId`.

Si los recursos ya existen en Azure, se adoptan con bloques `import` antes del primer apply.

## Agregar

- **Un stack a un ambiente**: crear `environments/<ambiente>/<stack>/terragrunt.hcl` (los `include` y las dependencias) y agregar su bloque en `environments/<ambiente>/terraform.tfvars`.
- **Un microservicio que lee secretos de Key Vault**: agregarlo a `workloads` del bloque `workload-identities` en `environments/<ambiente>/terraform.tfvars` (`namespace`; opcionales `service_account`, si no coincide con `service.name`, y `key_vault_secrets`, para limitar el acceso a esos secretos, con el nombre completo en Key Vault, prefijo incluido: `ms-orders-nodejs--db-password`).
- **Quien lee secretos del pipeline**: agregar *Key Vault Secrets User* en `role_assignments` de `environments/<ambiente>/key-vault-backend` o `key-vault-mobile` (su bloque en `environments/<ambiente>/terraform.tfvars`, salvo key-vault-backend de dev y qa, donde está en `terragrunt.hcl`). Los nombres coinciden con `keyvault.names` de `platform-workflows/secrets-kv`: si cambian, cambiar los dos.
- **Un stack nuevo**: carpeta en `stacks/` con su `unit.hcl`, `scripts/sync-common.sh`, `scripts/lock.sh` y la opción en el `infra-<ambiente>.yml` de cada ambiente donde se use.

## Identidades de GitHub por tribu

Los pipelines entran a Azure con una identidad por **tribu + squad + dominio + ambiente**, elegida por las custom properties del repo. Una sola federated credential cubre todos los repos con la misma combinación:

```
repository_owner_id:<org>:repo_property_tribu:<tribu>:repo_property_squad:<squad>:repo_property_dominio:<dominio>:environment:<ambiente>
```

| Pieza | Dónde |
|---|---|
| Tribus y sus squads, grupo que administra los secretos de cada tribu | `catalog/tribus.json` |
| Permisos de cada dominio (`key-vault-secrets`, `registry-push`, `aks-user`, `aks-deploy`, `functions`, `apim`) | `catalog/dominios.json` |
| Combinaciones con identidad en cada ambiente | `environments/<ambiente>/tribus/registro.json` (lo escribe el workflow) |
| Prefijo de los Key Vault y grupo de DevSecOps | bloque `tribus` de `environments/<ambiente>/terraform.tfvars` |
| Client ID y Key Vault de cada identidad | variable de organización `AZURE_GH_IDENTITIES` (la publica `infra-<ambiente>` después del apply) |

Cada identidad recibe los permisos de su dominio; `key-vault-secrets` es *Key Vault Secrets User* sobre el Key Vault de su tribu. Dentro de una tribu, todos sus squads y dominios ven los mismos secretos: el aislamiento de secretos es por tribu.

**Alta o baja** (on demand): workflow `github-identity` con tribu, squad, dominio, ambientes y acción (`alta`, `baja` o `subject`).

1. Valida la combinación contra el catálogo y la custom property `dominio` de la org, lista los repos que la tienen y abre un PR con el `registro.json` de cada ambiente.
2. El PR planifica `tribus`; al hacer merge, `infra-<ambiente>` aplica (con aprobación) y publica los client IDs en `AZURE_GH_IDENTITIES`.
3. El `alta` muestra en `dry-run` qué repos cambiarían de subject. Para cambiarlos, otra ejecución con `accion: subject` y `subject: aplicar` configura en esos repos la plantilla del subject (las cinco claves en orden), sin abrir PR ni tocar el registro. Hacerlo **después** del apply: cambia el login a Azure del repo y las credenciales con el subject por defecto dejan de servirle.

En los pipelines, `shared/azure-login` recibe `AZURE_GH_IDENTITIES`, lee tribu, squad, dominio y environment del propio token OIDC y usa esa identidad; `platform-secrets-kv` lee del Key Vault de la tribu. Si el repo no tiene las propiedades o la combinación no está registrada, se usa `AZURE_CLIENT_ID` como hasta ahora. Los workflows de chaos y de pruebas de carga y regresión siguen con su identidad propia (permisos sobre los namespaces `litmus` y `k6`): un repo que los use necesita esas credenciales con el subject nuevo antes de cambiar su plantilla.

**Reglas**

- Requisito único: `tribu`, `squad` y `dominio` habilitadas para el token OIDC en la configuración de Actions OIDC de la organización (admin de la org). Sin eso, GitHub rechaza la plantilla del subject (*not opted-in for OIDC token inclusion*).
- La tribu va en minúscula, sin guiones y con 13 caracteres como máximo: `kv-ncd-<tribu>-prd` no puede pasar de 24.
- La baja de la última identidad de una tribu en un ambiente se rechaza: el Key Vault tiene `prevent_destroy` y la protección de purga reserva su nombre 90 días.
- Agregar una tribu o un squad es un PR a `catalog/tribus.json`; agregar un dominio, a `catalog/dominios.json` y a los valores permitidos de la custom property (`workflows-self-service-github-org-custom-properties` en `platform-workflows`).
- Solo los actores de la organización editan las custom properties: quien cambie `tribu`, `squad` o `dominio` de un repo cambia sus accesos en Azure.

## En tu equipo

Terraform 1.17 y Terragrunt 1.2, con `az login` y lectura del state:

```bash
export ARM_SUBSCRIPTION_ID=<id> ARM_TENANT_ID=<id> TFSTATE_RESOURCE_GROUP=<rg> TFSTATE_STORAGE_ACCOUNT=<cuenta>
terragrunt plan -lock=false --working-dir environments/dev/aks         # un stack
terragrunt run --all --working-dir environments/dev -- plan -lock=false # todo el ambiente
terragrunt dag graph --working-dir environments/dev                    # dependencias
```

## Destruir

Terraform no destruye estos ambientes: AKS, APIM, ACR y Key Vault llevan `prevent_destroy` y las políticas bloquean borrarlos. `scripts/destroy.sh` borra por resource group con `az`, y lo usan el workflow `infra-destroy` y tu equipo.

Antes de destruir, deshabilitar en Actions los workflows `infra-*` (salvo `infra-destroy`) y `drift-*`, para que un push o el horario no vuelvan a crear nada.

**Workflow `infra-destroy`** (manual): eliges el ambiente o `all` y escribes el mismo valor en `confirm`. Corre con la identidad de apply de cada ambiente (environment `infra-<ambiente>`, con su aprobación), de a uno: tools, prod, qa, dev y shared al final. Borra los resource groups de los stacks y el APIM (purgado), y deja vacíos los states para poder volver a desplegar con `infra-<ambiente>`. shared se niega a borrarse mientras exista otro ambiente. No toca el bootstrap.

**Script, para el desmontaje completo** (cuenta Owner, después del workflow o en su lugar):

```bash
scripts/destroy.sh --env all --subscription <id> --bootstrap \
  --state-account <cuenta> --state-subscription <id> --state-resource-group rg-tfstate   # muestra los comandos
scripts/destroy.sh …  --apply                                                           # los ejecuta, pide confirmar
```

| Opción | Qué borra |
| --- | --- |
| `--env <ambiente>` | Los resource groups de los stacks del ambiente y su APIM (purgado). |
| `--env all` | Todos los ambientes, de tools a shared, más `NetworkWatcherRG` y `DefaultResourceGroup-*`. |
| `--reset-state` | Deja vacíos los states de los stacks del ambiente (lo usa el workflow). |
| `--bootstrap` | Además, las identidades `id-infra-*`, sus roles y el contenedor de state del ambiente. |
| `--state-resource-group` | Con `--env all --bootstrap`: el resource group del state completo en lugar de cada contenedor. |
| `--confirm <ambiente>` | Confirma sin preguntar (CI). |

Los Key Vault tienen purge protection: quedan en soft-delete 90 días, sin costo, y sus nombres siguen reservados; para volver a desplegar antes, recuperarlos con `az keyvault recover` o cambiar `key_vault_name`. En GitHub quedan los environments `infra-*` y sus secrets, que se borran a mano.

## Decisiones que conviene conocer

- **API de AKS pública** (solo Entra ID y RBAC): los runners son de GitHub. Con runners en la VNet, usar `private_cluster_enabled = true`.
- **Key Vault solo por private endpoint**: los secretos se cargan desde la VNet.
- **`rg-apim` es compartido**: lo crea dev y qa lo reutiliza, así que dev va primero.
- **APIM clásico** (`Developer_1` en qa) tarda de 30 a 60 minutos en crearse.
- **dev y shared van dimensionados para la cuenta de prueba de Azure** (200 USD, 4 vCPU por región):
  - AKS: sistema con un nodo `Standard_D2als_v6` (2 vCPU, 4 GB) y apps de 1 a 3 nodos `Standard_D2as_v6` (2 vCPU, 8 GB, para Argo CD, Argo Rollouts, Istio y Prometheus) con el cluster autoscaler; la serie B no está permitida en la cuenta de prueba; sin zonas y con disco de SO de 30 GB;
  - APIM `Consumption_0` sin VNet;
  - Functions sin plan de App Service: el bloque `module "plan"` de `stacks/functions` está comentado porque la cuenta de prueba no tiene cuota para `Y1` ni `B1`; el stack solo crea `rg-func-<ambiente>`;
  - Log Analytics con tope de 0,2 GB al día;
  - ACR `Basic`.
  Con esa cuota cabe un solo AKS, así que qa, prod y tools no se despliegan hasta pasar a pago por uso. Las actualizaciones de nodos de AKS necesitan un nodo extra y pueden fallar por cuota.
