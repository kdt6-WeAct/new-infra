# AWS 인프라 설계 (초안)

> 작성일: 2026-12-19 · 수정: 2026-12-21 · 상태: Terraform · 쿠버네티스 애드온 코드 작성 완료, **apply 전** (fmt · validate · 차트 렌더링 통과)
> 저장소: `kdt6-WeAct/new-infra` (이후 `infra` 로 이름 변경 예정)

---

## 1. 목표와 전제

| 항목 | 내용 |
|---|---|
| 목적 | 워크로드(web · was)를 EKS에서 운영하고, DR(Azure)로 넘어가도 서비스가 유지되는 기반 |
| 리전 | `ap-northeast-2` (서울), AZ 2개 (`2a`, `2c`) |
| 환경 | 하나 (dev/prod 분리 없음) |
| 비용 | 고려하지 않음 → 고가용성 우선 (NAT AZ별, RDS Multi-AZ) |
| 도메인 | 없음 → DNS 장애 조치 · HTTPS 방식은 DR 파트 결정 후 확정 |
| 인증 | 액세스 키 사용 금지. 로컬은 `aws login` 임시 자격 증명, CI는 GitHub OIDC |
| 이름 규칙 | `kdt6-weact-<리소스 약어>-<이름>` (예: `kdt6-weact-eks-main`) |

## 2. 구성도

![AWS 구성도 (draw.io)](images/aws-architecture-drawio.png)

- 사용자 요청은 진입점(미정) → 각 AZ의 ALB → private 서브넷의 web · was 파드 → db 서브넷의 RDS 순서로 흐른다.
- AZ 하나가 죽어도 다른 AZ의 NAT · 노드 · RDS(대기 → 주 전환)로 서비스가 이어진다.
- 원본은 `images/aws-architecture.drawio` 다. draw.io 로 열어 고친 뒤 PNG 로 다시 내보낸다.

### 2.1 구성 요소

| 구분 | 구성 요소 | 설명 |
|---|---|---|
| 진입 | IGW → ALB | Ingress 를 만들면 EKS Auto Mode 가 ALB 를 2개 AZ 에 생성 |
| public | NAT Gateway + EIP × 2 | AZ 마다 하나, private 서브넷의 외부 통신용 |
| private | web · was | 사용자 요청 처리, HPA 로 파드 수 조절 |
| private | Prometheus · Grafana · Alertmanager · metrics-server | 모니터링 · 알림 · 자동 확장 지표 |
| private | Argo CD | GitHub 저장소 → 클러스터 동기화 |
| private | External Secrets | Secrets Manager → K8s Secret (Pod Identity) |
| db | RDS MySQL 주 · 대기 | Multi-AZ 동기 복제, SG 는 EKS 클러스터 SG 에서 3306 만 허용 |
| 관리형 | EKS 컨트롤 플레인 · ECR · Secrets Manager · KMS · CloudWatch Logs · S3 · IAM | VPC 밖 AWS 관리 서비스 |

### 2.2 요청 흐름

![요청 흐름](images/request-flow.svg)

| 단계 | 구간 | 지나가는 것 |
|---|---|---|
| ① | 사용자 → 진입점 | 진입점 미정. 지금은 ALB 기본 주소(`*.elb.amazonaws.com`)로 바로 접속, HTTP 만 |
| ② | 진입점 → IGW → ALB | public 서브넷. ALB 는 web 의 Ingress 를 보고 Auto Mode 가 만든다 |
| ③ | ALB → web 파드 | 파드 IP 로 직접 전달 (`target-type: ip`). 헬스 체크를 통과한 파드만 받는다 |
| ④ | web → Service `was` | 클러스터 내부 주소 `http://was.weact.svc.cluster.local`, CoreDNS 가 이름 풀이 |
| ⑤ | Service → was 파드 | 여러 파드로 분산. 파드 수는 HPA 가 CPU 70% 기준으로 2~10개 조절 |
| ⑥ | was → RDS 주 | 3306, 보안 그룹은 EKS 클러스터 SG 만 허용. 접속 정보는 External Secrets 가 만든 Secret `was-db` 의 환경 변수 |

요청 밖의 흐름(점선): Argo CD 가 GitHub 의 `k8s/` 를 읽어 배포, Prometheus 가 web · was 지표 수집, 노드가 ECR 에서 이미지를 받는다.

## 3. Terraform 구성

### 3.1 폴더

![Terraform 루트와 적용 순서](images/terraform-roots.svg)

```
new-infra/
├── .github/
│   ├── workflows/terraform-dev.yml    # feat → dev PR: fmt · validate · trivy
│   ├── workflows/terraform-main.yml   # dev → main PR: 바뀐 루트 plan (gha-plan)
│   ├── workflows/terraform-apply.yml  # main 병합: apply (gha-apply)
│   └── scripts/changed-roots.sh       # 바뀐 루트만 골라냄 (global 제외)
├── rulesets/                          # dev · main 브랜치 보호 규칙 (JSON)
├── docs/                              # 이 문서와 구성도
├── infra/aws/
│   ├── global/            # 로컬 전용 (CI 제외): GitHub OIDC provider, gha-plan / gha-apply 역할
│   ├── shared/            # 수명이 긴 공용 리소스: ECR
│   ├── core/              # VPC · EKS · RDS (아래 모듈 3개를 이어 붙임)
│   ├── bootstrap-argocd/  # EKS 에 Argo CD 설치 + root Application
│   └── modules/
│       ├── network/       # VPC, 서브넷 3계층 × 2AZ, IGW, NAT(AZ별), 라우팅
│       ├── platform/      # EKS Auto Mode, KMS, 접근 항목, Pod Identity 역할
│       └── database/      # RDS MySQL, 서브넷 그룹, 보안 그룹, 파라미터 그룹
└── k8s/                   # Argo CD 가 동기화하는 매니페스트 (4절)
```

Terraform 폴더마다 같은 이름의 파일이 반복된다.

| 파일 | 역할 |
|---|---|
| `providers.tf` | AWS 리전, state 를 S3 에 저장하는 설정 (루트만) |
| `versions.tf` | 요구하는 Terraform · provider 버전 (모듈만) |
| `locals.tf` | 이름 규칙 · CIDR 같은 고정값. 값은 여기서만 바꾼다 |
| `variables.tf` | 모듈 입력값 |
| `datasources.tf` | 이미 있는 리소스 조회 (계정 ID, 클러스터 등) |
| `outputs.tf` | 다른 루트 · 모듈에 넘길 값 |
| `main-<대상>.tf` | 실제 리소스. 파일 이름 뒤가 담당 리소스 (예: `main-rds.tf`) |

- 루트(실행 폴더)는 **수명 주기**로 나눴다. core 를 지웠다 만들어도 ECR 이미지(shared)와 OIDC 역할(global)은 남는다.
- state 키: `aws/<루트>/terraform.tfstate`, 버킷은 init 때 `-backend-config="bucket=..."`로 넘긴다 (계정 ID가 들어가서 코드에 안 둠).
- 값 변경은 각 루트의 `locals.tf`에서만 한다 (tfvars 없음).
- 참고 자료(gallery-eks) 대비 바꾼 점: 서브넷을 `for_each`로 일반화, db 계층 · NAT 2개 추가, RDS 모듈 추가, EKS Secret KMS 암호화 · 로그 · Pod Identity 추가, Gateway API 대신 Ingress 사용(`local-exec` 제거), 환경(dev/prod) 분리 제거.

### 3.2 루트별 리소스

| 루트 | 주요 리소스 | 비고 |
|---|---|---|
| global | `aws_iam_openid_connect_provider`, 역할 `kdt6-weact-iamrole-gha-plan`(ReadOnly, PR) · `gha-apply`(Admin, main) | 이미 작성된 초안. 로컬에서 1회 apply |
| shared | ECR `kdt6-weact-ecr-web`, `kdt6-weact-ecr-was` | 태그 불변(IMMUTABLE), 푸시 시 스캔, KMS 암호화, 최근 30개 보관 |
| core / network | VPC, 서브넷 6개, IGW, EIP · NAT 2개, 라우팅 테이블 6개 | private 은 같은 AZ의 NAT 로, db 는 인터넷 경로 없음 |
| core / platform | EKS `kdt6-weact-eks-main` (1.36, Auto Mode), KMS 키, 클러스터 · 노드 역할, 접근 항목, Pod Identity 역할 | 아래 3.3 |
| core / database | RDS `kdt6-weact-rds-main` (MySQL 8.4, db.m7g.large, Multi-AZ) | 아래 3.4 |
| bootstrap-argocd | Helm `argo-cd` 10.20.12 (Argo CD v3.6.6), `argocd-apps` 2.0.9 (root → `k8s/argocd`) | 이후 배포는 전부 Git 으로 |

### 3.3 EKS (platform)

| 항목 | 설정 | 이유 |
|---|---|---|
| 모드 | **Auto Mode** (`general-purpose`, `system` 노드 풀) | 노드 생성 · 확장 · 축소, ALB, EBS, VPC CNI 를 EKS 가 관리 → 별도 LB Controller · Cluster Autoscaler 불필요. 성능 테스트 때 파드가 늘면 노드도 자동으로 늘어남 |
| 엔드포인트 | 공개 + 사설 | CI(GitHub 호스트 러너)가 bootstrap-argocd 에서 접속해야 함 |
| Secret 암호화 | 고객 관리형 KMS 키 (1년마다 자동 교체, 삭제 유예 7일) | etcd 의 쿠버네티스 Secret(예: `was-db` DB 비밀번호) 보호. EKS 기본 암호화(AWS 소유 키)보다 키 정책으로 접근 통제 · CloudTrail 감사 가능 · trivy 경고 해소. 한 번 켜면 끌 수 없고, 정리 시 클러스터를 먼저 지운 뒤 키를 지운다 |
| 로그 | api, audit, authenticator → CloudWatch | 감사 · 장애 분석 |
| 인증 | `API` 모드, 생성자 자동 관리자 끔 | 관리자는 코드(`locals.eks.access`)로만 지정 |
| 접근 항목 | `gha-apply` → 클러스터 관리자 / `gha-plan` → `argocd` 네임스페이스 관리자 | plan 이 Helm 기록(Secret)을 읽어야 해서 argocd 네임스페이스만 허용 |
| Pod Identity | `external-secrets` 서비스 계정 → `rds!db-*`, `kdt6-weact/*` 시크릿 읽기 | 앱 DB 비밀번호를 Secrets Manager 에서 주입 |

### 3.4 RDS (database)

![DB 비밀번호 흐름](images/db-secret-flow.svg)

| 항목 | 설정 | 이유 |
|---|---|---|
| 엔진 | MySQL 8.4 | Azure Database for MySQL 과 같은 엔진 → DR 복제 단순 |
| 가용성 | Multi-AZ | AZ 장애 시 자동 전환 (HA 시연) |
| 비밀번호 | `manage_master_user_password = true` | 코드 · state 에 비밀번호 없음. Secrets Manager 에 자동 생성 · 교체 |
| 네트워크 | db 서브넷, 공개 접근 끔, 보안 그룹은 EKS 클러스터 SG 에서 3306 만 허용 (egress 없음) | 앱 외에는 접근 불가 |
| 파라미터 | utf8mb4, Asia/Seoul, `binlog_format=ROW`, slow query 1초 | 한글 · 시간대 / **Azure 로 복제(Data-in replication) 대비** / 성능 테스트 병목 확인 |
| 백업 | 7일 보관 | binlog 유지 조건 · 시점 복구 |
| 기타 | 스토리지 암호화, IAM DB 인증, Performance Insights, error · slowquery 로그 CloudWatch 전송 | 보안 · 모니터링 |
| 실습용 | `deletion_protection = false`, `skip_final_snapshot = true` | destroy 가 막히지 않게. 발표 전 운영 수준으로 바꿀지 결정 |

## 4. 쿠버네티스 구성 (Argo CD)

`bootstrap-argocd` 가 Argo CD 와 root Application 하나만 설치한다. 나머지는 모두 Git 의 `k8s/` 에서 Argo CD 가 동기화한다 (App of Apps).

![EKS 클러스터 내부 구성](images/eks-cluster.svg)

| 네임스페이스 | 들어가는 것 | 배포 |
|---|---|---|
| `argocd` | Argo CD 서버 · 컨트롤러 · repo-server, root 앱 | Terraform (bootstrap-argocd) |
| (전역) | StorageClass `gp3`, IngressClass `alb` / ClusterSecretStore | wave -2 / 0 |
| `kube-system` | metrics-server × 2. CoreDNS · VPC CNI · EBS CSI · ALB 컨트롤러 · 노드는 Auto Mode 가 관리해서 설치하지 않는다 | wave -1 |
| `external-secrets` | ESO 컨트롤러 · 웹훅 · cert 컨트롤러 | wave -1 |
| `monitoring` | Prometheus · Alertmanager · Grafana · operator · node-exporter · kube-state-metrics | wave 0 |
| `weact` | web · was (Deployment · Service · HPA · PDB, web 은 Ingress, was 는 ExternalSecret) | wave 1 (이미지 전까지 꺼 둠) |

```
k8s/
├── argocd/                  # root 가 바라보는 폴더 (Application 만 둔다)
│   ├── platform.yaml              wave -2  기본 StorageClass · IngressClass
│   ├── metrics-server.yaml        wave -1  차트 3.14.0
│   ├── external-secrets.yaml      wave -1  차트 3.0.0 (Pod Identity)
│   ├── secret-store.yaml          wave  0  ClusterSecretStore
│   ├── kube-prometheus-stack.yaml wave  0  차트 96.9.1
│   ├── web.disabled.yaml          wave  1  이미지 준비 전이라 꺼 둠
│   └── was.disabled.yaml          wave  1
├── platform/                # storageclass.yaml (gp3, 기본) · ingressclass.yaml (alb, 기본)
├── secret-store/            # cluster-secret-store.yaml (aws-secrets-manager)
├── charts/app/              # web · was 공용 Helm 차트
└── apps/{web,was}/values.yaml  # 앱별 값 (TODO 만 채우면 됨)
```

| 항목 | 내용 |
|---|---|
| 동기화 순서 | Application 의 `sync-wave` 로 지정. Argo CD values 에 Application 헬스 체크를 추가해 root 가 앞 단계가 Healthy 가 될 때까지 기다린다 |
| Auto Mode 보완 | Auto Mode 는 StorageClass · IngressClass 를 기본으로 만들지 않아서 `platform` 에서 만든다 (EBS: `ebs.csi.eks.amazonaws.com`, ALB: `eks.amazonaws.com/alb`) |
| 비밀 값 | External Secrets 가 Pod Identity 역할로 Secrets Manager 를 읽는다. 서비스 계정 이름 `external-secrets` 가 core 의 Pod Identity 연결과 같아야 한다 |
| 모니터링 | 컨트롤 플레인(스케줄러 · etcd 등)은 AWS 관리라 수집을 끈다. 다른 네임스페이스의 ServiceMonitor 도 수집한다. 저장소는 gp3 (Prometheus 50Gi, 15일 보관) |
| 접속 | Argo CD · Grafana 는 당분간 `kubectl port-forward` (진입점 결정 후 Ingress) |

### 4.1 워크로드 차트 (`k8s/charts/app`)

web · was 가 같은 차트를 쓰고, 다른 값만 `k8s/apps/<앱>/values.yaml` 에 둔다. 이미지가 나오면 TODO 만 채우고 `web.disabled.yaml` → `web.yaml` 로 이름을 바꾸면 배포된다.

| 템플릿 | 내용 | 켜는 값 |
|---|---|---|
| Deployment | AZ 고르게 분산, 비 root 실행, readiness · liveness 확인 | 항상 |
| Service | ClusterIP 80 → 컨테이너 포트 | 항상 |
| Ingress | ALB (파드 IP 대상, 헬스 체크 경로 공유) | `ingress.enabled` (web 만) |
| HPA | CPU 70% 기준 2~10개 | `autoscaling.enabled` |
| PDB | 최소 1개 유지 | `podDisruptionBudget.enabled` |
| ExternalSecret | RDS 시크릿 → `<앱>-db` Secret → `DB_USERNAME` · `DB_PASSWORD` | `db.enabled` (was 만) |
| ServiceMonitor | Prometheus 가 `/metrics` 수집 | `metrics.enabled` |

이미지가 정해지면 채울 값 (워크로드 담당과 맞춘다):

| 값 | 어디서 |
|---|---|
| `image.repository` · `image.tag` | ECR 주소 (shared 출력) · CI 가 커밋 SHA 로 |
| `port` · `healthCheck.path` | 워크로드 |
| `db.host` · `db.secretName` | core 출력 `rds.endpoint` · `rds.master_user_secret_arn` |
| `db.envNames.*` | 워크로드가 읽는 환경 변수 이름 |

## 5. 적용 순서 (사용자가 직접 실행)

> 아직 아무것도 apply 하지 않았다. 아래는 순서 안내다.

| 순서 | 대상 | 어디서 | 방법 |
|---|---|---|---|
| 0 | bootstrap (state 버킷) | WSL 로컬 | `bootstrap/` 에서 `aws login` → `terraform init` → `apply`. 출력 `state_bucket` 을 적어 둔다. 이 폴더는 Git 에 안 올라가고 state 도 로컬에만 있다 |
| 1 | global (OIDC · CI 역할) | WSL 로컬 | `infra/aws/global/` 에서 `terraform init -backend-config="bucket=<state_bucket>"` → `apply`. 출력 `iamrole` 의 ARN 2개 |
| 2 | GitHub 시크릿 | gh CLI 또는 저장소 설정 | `AWS_PLAN_ROLE_ARN`(gha-plan), `AWS_APPLY_ROLE_ARN`(gha-apply), `TF_STATE_BUCKET` |
| 3 | shared · core · bootstrap-argocd | GitHub (CI) | dev → main PR → plan 결과가 PR 댓글로 달림 → 병합하면 apply 가 **shared → core → bootstrap-argocd** 순서로 하나씩 돈다 (EKS · RDS 생성에 20~30분) |
| 4 | 애드온 | Argo CD (자동) | bootstrap-argocd 가 끝나면 root 앱이 `k8s/argocd/` 를 wave 순서대로 동기화 |

- 처음에는 클러스터가 없어서 main PR 의 bootstrap-argocd plan 은 "클러스터 없음"으로 건너뛴다. apply 에서는 core 가 먼저 끝난 뒤 돌기 때문에 PR 을 나눌 필요가 없다.
- 로컬에서 kubectl 을 쓰려면 `core/locals.tf` 의 `eks.access` 에 본인 주체를 추가해야 한다 (TODO 주석 위치). 이것도 PR 로 apply 한 뒤 `aws eks update-kubeconfig --name kdt6-weact-eks-main --region ap-northeast-2`.

## 6. 검증 결과

| 검사 | 결과 |
|---|---|
| `terraform fmt -recursive` | 통과 |
| `terraform validate` (global, shared, core, bootstrap-argocd) | 4개 모두 통과 |
| `changed-roots.sh` | `bootstrap-argocd`, `core`, `shared` 감지 (global 제외 정상) |
| `k8s/` YAML 파싱 · 워크로드 차트 렌더링 (Terraform helm_template) | 통과 |
| 실제 클러스터 동작 | **미확인**. core apply 후 확인할 것: Auto Mode ALB 가 `alb.ingress.kubernetes.io/*` 어노테이션을 받는지, ESO 3.0 · kube-prometheus-stack 96.x 값 키, RDS MySQL 8.4 파라미터 그룹의 `binlog_format` 허용 여부 |
| trivy | **로컬 미실행** (설치 안 됨). dev PR 에서 처음 돌게 됨 |

trivy 에서 걸릴 가능성이 있는 항목과 대응:

| 항목 | 예상 | 대응 |
|---|---|---|
| EKS 공개 엔드포인트 | PR #3 에서 CRITICAL 2건 (AWS-0040, AWS-0041) | CI 접속에 필요 → `infra/aws/core/.trivyignore` 에 사유와 함께 예외 등록, dev 워크플로가 실행 폴더의 이 파일을 읽도록 수정 |
| VPC Flow Logs 없음 | MEDIUM 이하 | 필요하면 network 모듈에 추가 |
| RDS 삭제 보호 꺼짐 | MEDIUM 이하 | 실습용 의도 |

## 7. 결정이 남은 항목

| 항목 | 상태 | 영향 |
|---|---|---|
| 진입점 (도메인 없음) | DR 파트 결정 대기 | CloudFront 오리진 장애 조치 vs Route 53 (등록 안 된 이름으로 `dig` 시연). CloudFront 면 `shared` 또는 별도 루트에 추가. 지금은 ALB 기본 주소 · HTTP 만 가능 |
| 도메인 구매 | 미정 (진행관리자 확인 필요) | Route 53 에서 연 단위 유료 구매 (크레딧 적용 안 될 수 있음). 사면 ACM 인증서로 HTTPS, Route 53 장애 조치를 브라우저로 시연 가능 |
| 클러스터 진입 방식 | 현재 Ingress (ALB) | Envoy Gateway(Gateway API)로 바꾸면 경로별 지연 · 5xx 지표가 Prometheus 에 쌓이고 가중치 카나리가 쉬워진다. 대신 클러스터 안 Envoy 파드를 직접 운영하고 부하 테스트 때 병목 후보가 된다. 바꾸면 Application 1개 · Gateway 리소스 · 차트에 HTTPRoute 추가 |
| DR 방식 | DR 파트 선정 중 | 웜 스탠바이면 RDS → Azure MySQL 복제 설정, CI 에서 ACR 동시 푸시 추가 |
| 로컬 관리자 주체 | 사용자 입력 필요 | `core/locals.tf` TODO |
| 운영 보호 설정 | 발표 전 결정 | RDS 삭제 보호 · 최종 스냅샷 |

## 8. 다음 단계

1. 이 초안을 검토하고 개인 저장소에 반영 (feat 브랜치 → dev PR 에서 정적 검사 · trivy 확인).
2. global 로컬 apply → 시크릿 등록 → shared · core 를 main 병합으로 apply.
3. bootstrap-argocd apply → `k8s/argocd/` 의 애드온이 순서대로 동기화된다 (4절, 작성 완료). 6절의 미확인 항목을 이때 확인한다.
4. 워크로드(web · was) 이미지 CI: main 병합 시 빌드 → ECR 푸시 (Dockerfile 은 워크로드 담당)
5. 워크로드에 요구하는 조건: Dockerfile, 헬스 체크 경로, DB 접속 정보는 환경 변수, 세션은 DB 저장, 포트 · 호출 주소는 설정으로.
6. 성능 테스트(k6) → 리소스 · 병목 분석 → 여유가 있으면 AIOps (Alertmanager → Lambda → Bedrock → Slack).
