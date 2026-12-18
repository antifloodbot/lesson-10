# Lesson 10 — Terraform-модуль для баз даних (RDS / Aurora)

Terraform створює в AWS (`eu-north-1`) інфраструктуру з попередніх тем: VPC, ECR, EKS, Jenkins і Argo CD.
До неї додано універсальний модуль [`modules/rds`](modules/rds). Він створює **звичайну RDS-інстанцію** або **Aurora-кластер**
залежно від одного прапора `use_aurora`. Django-застосунок у кластері підключається до цієї бази.

## Структура проєкту

```
├── main.tf                  # Провайдери і підключення модулів
├── variables.tf             # Репозиторії, токен GitHub, тип нод, параметри бази (rds_*)
├── backend.tf               # Бекенд для стейту (S3 + DynamoDB)
├── outputs.tf               # Загальні виводи
├── Jenkinsfile              # CI-пайплайн
├── modules/
│   ├── s3-backend/          # S3-бакет і DynamoDB-таблиця для стейту
│   ├── vpc/                 # VPC, підмережі, NAT, маршрути
│   ├── ecr/                 # ECR-репозиторій
│   ├── eks/                 # Кластер, ноди, Metrics Server, EBS CSI driver
│   ├── rds/                 # ✅ Модуль бази даних
│   │   ├── rds.tf           #    aws_db_instance (use_aurora = false)
│   │   ├── aurora.tf        #    aws_rds_cluster + writer + reader-и (use_aurora = true)
│   │   ├── shared.tf        #    Subnet Group, Security Group, Parameter Group, пароль
│   │   ├── variables.tf     #    Змінні з типами, описами та дефолтами
│   │   └── outputs.tf       #    Однакові виводи для обох режимів
│   ├── jenkins/             # Jenkins: Helm-реліз, IAM-роль агента, job і credentials
│   └── argo_cd/             # Argo CD: Helm-реліз, секрети застосунку, Application
└── charts/django-app/       # Helm-чарт застосунку
```

## Модуль `rds`

### Що створюється

| Ресурс | `use_aurora = false` | `use_aurora = true` |
|---|---|---|
| `aws_db_subnet_group` | ✅ | ✅ |
| `aws_security_group` + вхідні правила на порт бази | ✅ | ✅ |
| `aws_db_parameter_group` з базовими параметрами | ✅ для інстансу | ✅ для writer і reader-ів |
| `aws_rds_cluster_parameter_group` | — | ✅ |
| `aws_db_instance` | ✅ | — |
| `aws_rds_cluster` | — | ✅ |
| `aws_rds_cluster_instance` (writer) | — | ✅ |
| `aws_rds_cluster_instance` (reader-и) | — | `aurora_replica_count` шт., з `multi_az = true` щонайменше 1 |
| `random_password` (якщо `password` не задано) | ✅ | ✅ |

Вибір режиму працює через `count`: `count = var.use_aurora ? 0 : 1` у [rds.tf](modules/rds/rds.tf) і `count = var.use_aurora ? 1 : 0`
в [aurora.tf](modules/rds/aurora.tf). Outputs однакові для обох режимів. Тому код, що використовує модуль (наприклад, Django),
не залежить від того, RDS це чи Aurora.

**Базові параметри** в Parameter Group:

| Рушій | Параметри за замовчуванням |
|---|---|
| `postgres` | `max_connections = 100`, `log_statement = ddl`, `work_mem = 4096` (кБ) |
| `mysql` | `max_connections = 100`, `general_log = 0`, `slow_query_log = 1`, `long_query_time = 2` |

У MySQL немає параметрів `log_statement` і `work_mem`, тому для нього взято найближчі аналоги: лог повільних запитів.
В Aurora ці параметри належать до рівня інстансу, а не кластера. Тому вони потрапляють у DB Parameter Group, а не в Cluster Parameter Group.
Статичні параметри (зі списку `pending_reboot_parameters`, наприклад `max_connections` для PostgreSQL) застосовуються з `apply_method = pending-reboot`.

Family для parameter group обчислюється автоматично: `postgres18`, `aurora-postgresql18`, `mysql8.4`, `aurora-mysql8.4`.

### Приклад використання

Мінімальний варіант (RDS PostgreSQL, `db.t4g.micro`):

```hcl
module "rds" {
  source = "./modules/rds"

  name       = "myapp-db"
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnet_ids

  allowed_cidr_blocks = [module.vpc.vpc_cidr_block]
}
```

Повний варіант. Так модуль підключено в [main.tf](main.tf), а значення передаються через змінні `rds_*`:

```hcl
module "rds" {
  source = "./modules/rds"

  name           = "lesson-10-db"
  use_aurora     = false          # true — Aurora-кластер
  engine         = "postgres"     # або "mysql"
  engine_version = null           # null — версія за замовчуванням модуля
  instance_class = null           # null — db.t4g.micro (RDS) / db.t4g.medium (Aurora)
  multi_az       = false

  db_name  = "django_db"
  username = "django"
  # password = "..."             # не задано — модуль згенерує пароль

  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  allowed_cidr_blocks = [module.vpc.vpc_cidr_block]

  parameters = {
    max_connections = "150"      # перевизначає базове значення
    log_statement   = "mod"
  }

  apply_immediately   = true
  skip_final_snapshot = true
}
```

Aurora PostgreSQL з двома reader-ами:

```hcl
module "rds" {
  source = "./modules/rds"

  name                 = "myapp-aurora"
  use_aurora           = true
  engine               = "postgres"
  instance_class       = "db.r7g.large"
  aurora_replica_count = 2

  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnet_ids
  allowed_security_group_ids = ["sg-0123456789abcdef0"] # SG застосунку, якому потрібен доступ
}
```

### Змінні

**Тип бази**

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `name` | `string` | — (обов'язкова) | Ідентифікатор інстансу/кластера і префікс імен усіх ресурсів. Малі літери, цифри, дефіс |
| `use_aurora` | `bool` | `false` | `true` — Aurora-кластер, `false` — одна RDS-інстанція |
| `engine` | `string` | `"postgres"` | `postgres` або `mysql`. З Aurora модуль сам використовує `aurora-postgresql` / `aurora-mysql` |
| `engine_version` | `string` | `null` | Версія рушія. `null` — дефолт модуля (див. нижче) |
| `instance_class` | `string` | `null` | Клас інстансу. `null` — `db.t4g.micro` для RDS, `db.t4g.medium` для Aurora |
| `multi_az` | `bool` | `false` | RDS: standby-копія в іншій AZ. Aurora: щонайменше один reader |
| `aurora_replica_count` | `number` | `0` | Кількість reader-ів Aurora (0–15). Для RDS ігнорується |

**Креденшели**

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `db_name` | `string` | `"appdb"` | База, що створюється разом із сервером |
| `username` | `string` | `"dbadmin"` | Головний користувач (до 16 символів, обмеження MySQL) |
| `password` | `string`, sensitive | `null` | Пароль. `null` — генерується 32-символьний пароль (output `password`) |

**Мережа**

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `vpc_id` | `string` | — (обов'язкова) | VPC для Security Group |
| `subnet_ids` | `list(string)` | — (обов'язкова) | Підмережі для DB Subnet Group, щонайменше 2 AZ. Зазвичай приватні |
| `port` | `number` | `null` | Порт. `null` — 5432 (postgres) або 3306 (mysql) |
| `allowed_cidr_blocks` | `list(string)` | `[]` | CIDR, яким дозволено підключення до порту бази |
| `allowed_security_group_ids` | `list(string)` | `[]` | Security Group, яким дозволено підключення |
| `publicly_accessible` | `bool` | `false` | Публічна IP-адреса бази |

**Сховище (лише RDS; Aurora масштабує сховище сама)**

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `allocated_storage` | `number` | `20` | Розмір диска, ГБ |
| `max_allocated_storage` | `number` | `0` | Межа автозбільшення диска, ГБ. `0` — вимкнено |
| `storage_type` | `string` | `"gp3"` | `gp3`, `gp2`, `io1`, `io2` |

**Параметри рушія**

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `parameter_group_family` | `string` | `null` | Family parameter group. `null` — обчислюється з engine і версії |
| `parameters` | `map(string)` | `{}` | Параметри DB Parameter Group поверх базових. Однаковий ключ перевизначає базове значення |
| `cluster_parameters` | `map(string)` | `{}` | Параметри Aurora Cluster Parameter Group (наприклад, `timezone`) |
| `pending_reboot_parameters` | `list(string)` | `max_connections`, `shared_buffers`, … | Статичні параметри, що застосовуються після перезапуску |

**Бекапи та обслуговування**

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `backup_retention_period` | `number` | `1` | Дні зберігання бекапів. Aurora — щонайменше 1 |
| `skip_final_snapshot` | `bool` | `true` | Не робити фінальний снапшот під час видалення. Для продакшну — `false` |
| `deletion_protection` | `bool` | `false` | Захист від видалення. Для продакшну — `true` |
| `apply_immediately` | `bool` | `false` | Застосовувати зміни одразу, а не у вікні обслуговування |
| `auto_minor_version_upgrade` | `bool` | `true` | Автоматичне оновлення мінорної версії |
| `tags` | `map(string)` | `{}` | Додаткові теги |

### Outputs

`endpoint` (хост для запису), `reader_endpoint`, `port`, `db_name`, `username`, `password` (sensitive), `engine`, `engine_version`,
`instance_class`, `identifier`, `arn`, `is_aurora`, `security_group_id`, `subnet_group_name`, `parameter_group_name`,
`cluster_parameter_group_name` (null для RDS), `aurora_instance_ids`.

### Як змінити тип бази, engine, клас інстансу

У root-проєкті параметри бази винесено в змінні `rds_*` ([variables.tf](variables.tf)). Їх можна задати в `terraform.tfvars`
або через `-var`:

| Що змінити | `terraform.tfvars` |
|---|---|
| RDS → Aurora | `rds_use_aurora = true` |
| PostgreSQL → MySQL | `rds_engine = "mysql"` |
| Версія рушія | `rds_engine_version = "17.6"` (family parameter group зміниться сама) |
| Клас інстансу | `rds_instance_class = "db.t4g.small"` |
| Multi-AZ | `rds_multi_az = true` |
| Параметри рушія | `rds_parameters = { max_connections = "200", work_mem = "8192" }` |

```bash
terraform plan -var rds_use_aurora=true    # подивитися, що зміниться
terraform apply -var rds_use_aurora=true
```

Версії за замовчуванням (доступні в `eu-north-1`):

| Рушій | `use_aurora = false` | `use_aurora = true` |
|---|---|---|
| `postgres` | `18.6` | `18.6` |
| `mysql` | `8.4.13` | `8.4.mysql_aurora.8.4.12` |

Список доступних версій і класів інстансів:

```bash
aws rds describe-db-engine-versions --region eu-north-1 --engine aurora-postgresql \
  --query "DBEngineVersions[].EngineVersion"
aws rds describe-orderable-db-instance-options --region eu-north-1 --engine postgres \
  --engine-version 18.6 --query "OrderableDBInstanceOptions[].DBInstanceClass"
```

> ⚠️ Зміна `use_aurora` або `engine` **видаляє стару базу разом із даними** і створює нову. Перед цим зробіть дамп.
> Зміна `instance_class` або `multi_az` виконується без втрати даних (з коротким простоєм).

**Django і тип бази.** Django-застосунок працює з PostgreSQL. З `rds_engine = "postgres"` Terraform передає в Argo CD
адресу бази, ім'я, користувача й пароль. Тоді навчальний Postgres у кластері вимикається. З `rds_engine = "mysql"` база створюється,
а Django лишається на Postgres у кластері.

## Вимоги

- Terraform >= 1.5, AWS CLI v2, kubectl
- AWS-акаунт з правами на S3, DynamoDB, VPC/EC2, ECR, EKS, IAM, RDS
- Fine-grained токен GitHub: доступ лише до `lesson-10`, дозвіл **Contents: Read and write**
- У `lesson-10` є гілка `main`: у неї Jenkins пушить новий тег образу, за нею стежить Argo CD

> ⚠️ EKS, ноди, NAT Gateway, RDS/Aurora, EBS і балансувальник тарифікуються погодинно. Aurora дорожча за RDS
> (найменший клас — `db.t4g.medium`). Після перевірки видаліть ресурси (див. «Видалення»).

## Як запустити

### 1. Змінні

```bash
cp terraform.tfvars.example terraform.tfvars   # файл у .gitignore
# впишіть токен GitHub і, за потреби, змінні rds_*
```

Якщо ви входите в AWS через `aws login` і Terraform відповідає `No valid credential sources found`:

```bash
eval "$(aws configure export-credentials --format env)"
```

### 2. Створення ресурсів

Бакет для стейту створює цей же проєкт, тому перший запуск відбувається з локальним стейтом:

```bash
mv backend.tf backend.tf.disabled
terraform init
terraform apply

# Переносимо стейт у S3
mv backend.tf.disabled backend.tf
terraform init -migrate-state   # відповісти "yes"
```

Створення RDS займає ~5–10 хвилин, Aurora ~10–15 хвилин, EKS ~15 хвилин.

### 3. Перевірка бази

```bash
terraform output db_engine
terraform output db_endpoint
terraform output -raw db_password; echo
```

База доступна лише з VPC, тому підключаємося з тимчасового пода в EKS:

```bash
aws eks update-kubeconfig --region eu-north-1 --name "$(terraform output -raw eks_cluster_name)"

kubectl run psql --rm -it --restart=Never --image=postgres:18-alpine \
  --env PGPASSWORD="$(terraform output -raw db_password)" -- \
  psql -h "$(terraform output -raw db_endpoint)" -U django -d django_db \
  -c "SHOW max_connections;" -c "SHOW log_statement;" -c "SHOW work_mem;"
```

Очікувані значення: `100`, `ddl`, `4MB`. Parameter Group в AWS:

```bash
aws rds describe-db-parameters --region eu-north-1 --source user \
  --db-parameter-group-name "$(terraform output -raw db_parameter_group_name)" \
  --query "Parameters[].[ParameterName,ParameterValue,ApplyMethod]" --output table
```

### 4. Застосунок

```bash
kubectl -n django-app get pods,svc
HOST=$(kubectl -n django-app get svc django-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl "http://$HOST"    # "Connected to PostgreSQL: ..." — тепер це RDS
```

## CI/CD (з попередньої теми)

- **Jenkins** (`kubectl -n jenkins port-forward svc/jenkins 8080:8080`, пароль: `terraform output -raw jenkins_admin_password`).
  Job `django-app` збирає образ із [lesson-4](https://github.com/antifloodbot/lesson-4) через Kaniko, пушить його в ECR
  і записує тег у `charts/django-app/values.yaml` гілки `main`.
- **Argo CD** (`kubectl -n argocd port-forward svc/argocd-server 8081:80`, пароль: `terraform output -raw argocd_admin_password`).
  Стежить за `charts/django-app` у гілці `main` і розгортає застосунок. Адресу бази й пароль передає Terraform
  через параметри Application і Kubernetes Secret, тому в Git їх немає.

До завершення першої збірки Jenkins поди Django мають статус `ImagePullBackOff`: у чарті ще стоїть тег `none`.

## Видалення

Спочатку видаляємо застосунок: його балансувальник створив Kubernetes, і без цього кроку VPC не видалиться.

```bash
kubectl -n argocd delete application django-app   # чекає видалення всіх ресурсів

# Переносимо стейт локально, бо destroy видаляє і S3-бакет
mv backend.tf backend.tf.disabled
terraform init -migrate-state   # відповісти "yes"
terraform destroy
mv backend.tf.disabled backend.tf
```

Для повторного запуску після `destroy` знову виконайте крок «Створення ресурсів»: бакет і таблиця для стейту створюються першими, з локальним стейтом.

Перевірка, що баз не лишилося:

```bash
aws rds describe-db-instances --region eu-north-1 --query "DBInstances[].DBInstanceIdentifier"
aws rds describe-db-clusters  --region eu-north-1 --query "DBClusters[].DBClusterIdentifier"
```
