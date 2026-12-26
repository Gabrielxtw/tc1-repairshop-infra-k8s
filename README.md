# tc1-repairshop-infra-k8s

Infraestrutura Kubernetes do **TC1 RepairShop**, o sistema da oficina mecânica do Tech Challenge
(FIAP POSTECH SOAT, Fase 3). Este repositório cria com Terraform, em dois stacks:

- `cluster/`: a rede e o cluster **Amazon EKS** onde a API roda, na AWS;
- `observability/`: o monitoramento com **Datadog** (agent no cluster, métricas, alertas, dashboard
  e teste de uptime).

O projeto está dividido em 4 repositórios:

| Repositório | Conteúdo |
|---|---|
| [TC-1-auto-repair](https://github.com/Gabrielxtw/TC-1-auto-repair) | API .NET, Dockerfile e manifests Kubernetes |
| **tc1-repairshop-infra-k8s** (este) | Rede (VPC) e cluster EKS |
| [tc1-repairshop-infra-db](https://github.com/Gabrielxtw/tc1-repairshop-infra-db) | Banco de dados gerenciado (Amazon RDS for SQL Server) |
| [tc1-repairshop-lambda-auth](https://github.com/Gabrielxtw/tc1-repairshop-lambda-auth) | Function serverless de autenticação por CPF |

## Arquitetura

```mermaid
flowchart LR
    subgraph vpc["VPC 10.0.0.0/16 · 2 subnets públicas (use1-az1, use1-az2)"]
        igw["Internet Gateway"] --- nodes["Node group gerenciado<br/>t3.small · 1 a 3 nós<br/>metrics-server (HPA)"]
        cp["EKS 1.36<br/>control plane"] --- nodes
    end
    state[("S3<br/>tc1-repairshop/k8s.tfstate")]
    db["tc1-repairshop-infra-db"] -.->|"lê vpc_id, subnets<br/>e SG do cluster"| state
    app["TC-1-auto-repair<br/>(deploy da API)"] -.->|"kubectl no cluster<br/>tc1-repairshop"| cp
```

## Tecnologias

- Terraform 1.16, com state no S3 e lock nativo, e provider AWS 6.x
- Amazon EKS 1.36, node group gerenciado (Amazon Linux 2023) e add-on metrics-server
- Datadog (site US5): agent via Helm, APM, logs, monitores, dashboard e Synthetics, com os
  providers Terraform helm 3.x e datadog 3.x
- GitHub Actions
- AWS Academy Learner Lab (us-east-1)

## O que é criado (11 recursos)

| Arquivo | Recursos | Por quê |
|---|---|---|
| `cluster/network.tf` | VPC, 2 subnets públicas (uma por AZ), Internet Gateway e rotas. O security group padrão da VPC fica sem regras. | O EKS exige 2 AZs. Subnets públicas evitam o custo de um NAT; os security groups bloqueiam a entrada vinda da internet. |
| `cluster/eks.tf` | Cluster EKS 1.36, node group (t3.small, 1 a 3 nós) e add-on metrics-server | Roda a API; o metrics-server fornece as métricas do HPA. |
| `cluster/outputs.tf` | — | Dados que os outros repositórios usam (abaixo). |

O lab não deixa criar IAM roles, então o cluster e os nós usam a `LabRole` que já existe.
Os parâmetros (região, versão, tamanhos) têm default em `cluster/variables.tf`.

## Outputs (contrato com os outros repositórios)

| Output | Quem usa |
|---|---|
| `cluster_name` | Pipeline da aplicação (`aws eks update-kubeconfig`) |
| `configure_kubectl` | Comando pronto para acessar o cluster |
| `vpc_id`, `public_subnet_ids` | infra-db: subnet group e security group do RDS |
| `cluster_security_group_id` | infra-db: o banco só aceita conexões vindas deste security group (nós e pods) |

O infra-db lê esses valores direto deste state (`terraform_remote_state`), por isso a key
`tc1-repairshop/k8s.tfstate` e os nomes dos outputs não devem mudar.

## Observabilidade (`observability/`)

Stack separado (key `tc1-repairshop/observability.tfstate`), aplicado depois do `cluster/`. Atende
aos requisitos de monitoramento do Tech Challenge:

| Requisito | Como |
|---|---|
| Latência das APIs | APM: o *admission controller* do Cluster Agent injeta o tracer .NET nos pods com a label `admission.datadoghq.com/enabled: "true"`, sem mudar a imagem. Monitor de p95 acima de 1 s. |
| CPU e memória do Kubernetes | Agent (DaemonSet) e kube-state-metrics; gráficos por pod e réplicas do HPA no dashboard |
| Healthchecks e uptime | Teste Synthetics em `GET /health` a cada 5 min (criado quando `public_api_url` é informada); monitor de pods indisponíveis |
| Alertas de falha nas ordens de serviço | Monitor do evento de log `ServiceOrderProcessingFailed` e monitor de 5xx nos endpoints de OS |
| Logs estruturados com correlação | O agent coleta o stdout dos containers e interpreta JSON; o `trace_id` liga log e trace |
| Dashboard: volume diário de OS, tempo médio por status, erros nas integrações | Métricas geradas a partir dos logs (`repairshop.service_order.opened`, `repairshop.service_order.time_in_status`, `repairshop.integration.errors`) e o dashboard **TC1 RepairShop** |

| Arquivo | Conteúdo |
|---|---|
| `agent.tf`, `values/datadog.yaml` | Agent e Cluster Agent do Datadog (Helm, namespace `datadog`) |
| `log_metrics.tf` | Métricas derivadas dos eventos de log da API |
| `monitors.tf` | 5 monitores, com aviso por e-mail para `alert_recipients` |
| `synthetics.tf` | Teste de uptime |
| `dashboard.tf` | Dashboard |

As métricas e os alertas de negócio dependem dos eventos de log que a API emite. O contrato (nomes dos
eventos e campos, labels do Deployment, endpoint `/health`) está em
[`docs/observability.md`](https://github.com/Gabrielxtw/TC-1-auto-repair/blob/main/TC1.RepairShop/docs/observability.md)
no repositório da aplicação.

Pré-requisitos: uma conta Datadog (o Student Developer Pack cria a conta no site US5) com uma API key
e uma application key. Localmente, passe as chaves por variável de ambiente:

```bash
export TF_VAR_datadog_api_key=... TF_VAR_datadog_app_key=...
cd observability
terraform init -backend-config="bucket=tc1-repairshop-tfstate-$(aws sts get-caller-identity --query Account --output text)"
terraform plan -out=tfplan
terraform apply tfplan
```

O lab não permite criar IAM roles, então a integração AWS do Datadog (métricas do CloudWatch, como RDS
e API Gateway) não é usada; a latência vem do APM da própria API.

## Ordem entre os repositórios

- **Subir:** infra-k8s (`cluster/`, depois `observability/`) → infra-db → lambda-auth → aplicação.
- **Destruir:** aplicação (o `kubectl delete` remove o Load Balancer, que prende a VPC) → lambda-auth →
  infra-db → infra-k8s (`observability/`, depois `cluster/`).

## Como usar

Pré-requisitos: Terraform 1.11+, AWS CLI v2 e kubectl. Os comandos rodam em bash (Git Bash no
Windows), a partir da pasta `cluster/`.

1. **Credenciais**: no Learner Lab, *Start Lab* → *AWS Details* → *AWS CLI: Show*, e copie as três
   linhas para `~/.aws/credentials`. Elas expiram a cada sessão (~4 h).
2. **Bucket do state**, uma vez por conta (o lab bloqueia criar buckets pelo Terraform). A pipeline
   já faz isso sozinha; localmente, se o bucket já existir, pule o `create-bucket`:
   ```bash
   BUCKET=tc1-repairshop-tfstate-$(aws sts get-caller-identity --query Account --output text)
   aws s3api create-bucket --bucket "$BUCKET" --region us-east-1
   aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
   ```
3. **Subir** (15 a 20 min). Revise o plano antes do apply:
   ```bash
   terraform init -backend-config="bucket=tc1-repairshop-tfstate-$(aws sts get-caller-identity --query Account --output text)"
   terraform plan -out=tfplan
   terraform apply tfplan
   ```
4. **Acessar o cluster**:
   ```bash
   aws eks update-kubeconfig --region us-east-1 --name tc1-repairshop
   kubectl get nodes
   ```
5. **Destruir ao terminar**, depois da aplicação, do banco e do stack `observability/` (mesmos
   comandos, rodados na pasta `observability/`). Parar o lab não basta: o EKS continua cobrando.
   ```bash
   terraform plan -destroy -out=tfplan
   terraform apply tfplan
   ```

## Pipeline (GitHub Actions)

`.github/workflows/terraform.yml`:

| Evento | O que roda |
|---|---|
| Pull request para `main` ou `homolog` | **Validate**: `fmt`, `init` e `validate` dos dois stacks, sem credenciais |
| Pull request para `main` | **Only homolog into main** (`branch-policy.yml`): só aceita PRs vindos da `homolog` |
| Push em `homolog` | Validate e `terraform plan` de `cluster`, depois de `observability` |
| Push em `main` (merge de PR da `homolog`) | Validate e `terraform apply` de `cluster`, depois de `observability`. Sem os secrets `DD_*`, o stack `observability` é pulado com um aviso |
| *Run workflow* (manual) | `plan`, `apply` ou `destroy` de um stack; `apply` e `destroy` só a partir da `main` |

Secrets do repositório: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` e `AWS_SESSION_TOKEN`,
atualizados a cada sessão do lab, e `DD_API_KEY` e `DD_APP_KEY`, do Datadog.

As branches `main` (produção) e `homolog` são protegidas: mudanças entram só por pull request, com o
check **Validate** verde, e a `main` só recebe PRs da `homolog`. Homologação e produção rodam no
mesmo cluster, em namespaces separados, então há uma única infraestrutura: a `homolog` só mostra o
plano, e só a `main` altera a infraestrutura.

## APIs

Este repositório não expõe APIs. O Swagger da API está documentado no
[repositório da aplicação](https://github.com/Gabrielxtw/TC-1-auto-repair).

## Custos

Ligado: ~US$ 0,15/h (control plane do EKS e 2 nós t3.small). Com o lab parado, o control plane do
EKS continua cobrando (~US$ 2,50/dia). O crédito do lab é de US$ 50, então destrua o ambiente quando
não estiver usando.

## Limitações

Escolhas para um ambiente acadêmico com crédito limitado:

- Subnets públicas sem NAT e endpoint do EKS público (com autenticação IAM).
- Sem logs do control plane nem VPC Flow Logs, por custo.
- Secrets do Kubernetes com a criptografia padrão do EKS, sem chave KMS própria; sem IRSA (o lab não
  permite criar roles).
