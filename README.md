# Isajjim Infra

이삿찜 서버의 클라우드 설정을 Terraform으로 관리합니다.

| 환경 | 내용 | 상태 |
| --- | --- | --- |
| [AWS](#aws) | 백엔드 서버(EC2)와 자동 배포 | 사용 |
| [GCP](#gcp) | AI 서버(GPU VM) | 현재 사용하지 않음 |

## 저장소 구조

```text
terraform/
  environments/
    aws/                 # AWS 환경 진입점
    gcp/                 # GCP 환경 진입점
  modules/
    aws/
      compute/           # 백엔드 EC2 서버와 IAM 역할
      github_actions/    # GitHub Actions 배포 역할과 배포 명령
      registry/          # ECR
    gcp/
      compute/           # AI VM
      github_actions/    # Workload Identity Federation 및 배포 IAM
      iam/               # AI VM 서비스 계정
      networking/        # VPC, 서브넷, IP, 방화벽
      registry/          # Artifact Registry
      secrets/           # Secret Manager secret 및 IAM
terraform.tfvars.example # GCP 전용
```

## 공통 주의사항

Terraform state는 로컬에만 있고 Git에 올리지 않습니다. 잃어버리면 만들어 둔 리소스를 다시 가져와야 하므로 `terraform.tfstate`를 따로 보관합니다.

## AWS

백엔드 저장소의 `dev`에 푸시하면 서버에 자동으로 배포됩니다.

```text
GitHub Actions (Isajjim-Backend, dev)
  -> OIDC로 배포 역할을 받음 (저장된 AWS 키 없음)
  -> CI가 만든 이미지를 GHCR에서 ECR로 복사
  -> SSM으로 서버에 배포 명령 전송 (SSH 포트를 열지 않음)

EC2 서버
  -> 해당 커밋의 소스를 받아 scripts/deploy-ec2.sh 실행
  -> ECR에서 이미지를 받아 컨테이너 전환
```

비밀 값은 서버의 `.env`, `server.env`, `configs/firebaseKey.json`에만 있습니다. Terraform과 GitHub에는 넣지 않습니다.

### AWS 관리 리소스

- EC2 서버: 콘솔에서 만든 `isajjim-ai`(`t4g.small`)를 가져와 IAM 역할, 메타데이터 보안 설정, 이름만 관리합니다. 네트워크, 보안 그룹, 디스크, 고정 IP는 관리하지 않습니다.
- 서버 IAM 역할: SSM 연결과 백엔드 이미지 받기
- ECR 저장소 `isajjim-backend`: 최근 이미지 5개 보관
- GitHub Actions 배포 역할: `FitTruck/Isajjim-Backend`의 `dev` 환경만 사용 가능
- SSM 문서 `isajjim-backend-deploy`: 서버에서 실행할 배포 명령

### AWS 처음 설정하기

> 2026-12-24에 3단계 적용과 4단계 SSM 연결까지 마쳤습니다. 이후 변경은 그때의 state 파일로만 계획하고 적용합니다. state 없이 적용하면 이미 있는 리소스를 다시 만들려다 실패합니다.

Terraform `>= 1.7`, AWS CLI, GitHub CLI가 필요합니다. 변수 기본값이 현재 서버에 맞춰져 있어 `terraform.tfvars`는 필요 없습니다.

1. IAM, EC2, ECR, SSM을 관리할 수 있는 계정으로 로그인하고 대상 계정이 맞는지 확인합니다.

   ```bash
   aws sts get-caller-identity
   ```

2. 변경 계획을 확인합니다.

   ```bash
   terraform -chdir=terraform/environments/aws init
   terraform -chdir=terraform/environments/aws plan -out=aws.tfplan
   ```

   `aws_instance.backend`가 `updated in-place`와 `imported from`으로 나오고, 마지막 줄이 `1 to import`, `0 to destroy`여야 합니다.

   > **`must be replaced`나 `destroy`가 하나라도 보이면 적용하지 않습니다.** 서버의 디스크에 MySQL 데이터가 있어 서버를 새로 만들면 데이터가 사라집니다.

   AWS 계정에 GitHub OIDC provider가 이미 있으면(`aws iam list-open-id-connect-providers`) 새로 만들 수 없으므로 먼저 가져온 뒤 다시 계획합니다.

   ```bash
   terraform -chdir=terraform/environments/aws import \
     module.github_actions.aws_iam_openid_connect_provider.github \
     arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com
   ```

3. 확인한 계획을 그대로 적용합니다.

   ```bash
   terraform -chdir=terraform/environments/aws apply aws.tfplan
   ```

4. 서버에서 SSM 에이전트를 다시 시작해 새 역할을 읽게 합니다.

   ```bash
   sudo snap restart amazon-ssm-agent
   ```

   몇 분 안에 `Online`이 나오는지 확인합니다.

   ```bash
   aws ssm describe-instance-information --region ap-northeast-2 \
     --query 'InstanceInformationList[].[InstanceId,PingStatus]' --output text
   ```

5. GitHub의 `dev` 환경을 `dev` 브랜치에서만 쓰도록 제한합니다. 제한하지 않으면 저장소에 쓰기 권한이 있는 사람이 다른 브랜치에서도 배포할 수 있습니다.

   ```bash
   gh api -X PUT repos/FitTruck/Isajjim-Backend/environments/dev \
     -F 'deployment_branch_policy[protected_branches]=false' \
     -F 'deployment_branch_policy[custom_branch_policies]=true'
   gh api -X POST repos/FitTruck/Isajjim-Backend/environments/dev/deployment-branch-policies -f name=dev
   ```

6. [배포를 켜기 전 조건](#배포를-켜기-전-조건)을 모두 확인한 뒤 GitHub 저장소 변수를 등록합니다. `AWS_DEPLOY_ROLE_ARN`이 등록되면 다음 `dev` 푸시부터 배포되므로 마지막에 등록합니다.

   ```bash
   tf() { terraform -chdir=terraform/environments/aws output -raw "$1"; }
   gh variable set ECR_REPOSITORY_URL -R FitTruck/Isajjim-Backend --body "$(tf ecr_repository_url)"
   gh variable set AWS_INSTANCE_ID -R FitTruck/Isajjim-Backend --body "$(tf instance_id)"
   gh variable set AWS_DEPLOY_ROLE_ARN -R FitTruck/Isajjim-Backend --body "$(tf github_actions_role_arn)"
   ```

### 배포를 켜기 전 조건

- 백엔드의 `server.env` 지원과 Gemini 분석 변경이 `dev`에 머지되어 있습니다. 그 전 버전은 서버의 DB 주소와 분석 설정이 든 `server.env`를 읽지 않습니다.
- 서버에 인증서가 발급되어 있고 Nginx가 실행 중입니다. 아니면 배포가 아무것도 바꾸지 않고 실패합니다.
- 이번 버전에 필요한 DB 스키마 SQL을 적용했습니다. 앱은 시작할 때 스키마를 검사하고, 맞지 않으면 켜지지 않습니다.

### AWS 운영

- 배포를 멈추려면 `gh variable delete AWS_DEPLOY_ROLE_ARN -R FitTruck/Isajjim-Backend`를 실행합니다.
- 이전 버전으로 되돌리려면 GitHub Actions에서 그 버전의 `deploy` 작업만 다시 실행합니다. DB는 되돌아가지 않습니다.
- API 도메인이나 배포 폴더를 바꾸려면 `variables.tf`의 기본값을 고치고 다시 적용합니다. 다음 배포부터 반영됩니다.
- 설정을 고친 뒤에는 AWS에 접속하지 않는 검사를 먼저 실행합니다.

  ```bash
  terraform -chdir=terraform/environments/aws validate
  terraform -chdir=terraform/environments/aws test
  ```

## GCP

> 현재 사용하지 않습니다. AI 분석은 백엔드가 Gemini를 직접 호출해 처리합니다.

GCP에 AI 전용 VM, VPC, 방화벽, Secret Manager, Artifact Registry, GitHub Actions Workload Identity Federation을 구성합니다.

### 아키텍처

```text
GitHub Actions
  -> Workload Identity Federation
  -> Artifact Registry push
  -> IAP SSH deploy
  -> GCE AI VM

Backend
  -> HTTP request to AI VM :8000

GCE AI VM
  -> Docker container
  -> Secret Manager: AUTH_TOKEN, HF_TOKEN
  -> Artifact Registry pull
```

### 관리 리소스

- Compute Engine AI VM
  - 머신 타입: `g2-standard-4`
  - GPU: NVIDIA L4
  - OS: Ubuntu 24.04 LTS
  - 부트 디스크: 100GB `pd-balanced`
  - 시작 스크립트로 Docker, NVIDIA 드라이버, NVIDIA Container Toolkit 설치
- AI 전용 VPC와 서브넷
  - VPC: `${project_name}-ai-vpc`
  - 서브넷 CIDR 기본값: `10.10.0.0/24`
- 방화벽 규칙
  - SSH: IAP 전용, `35.235.240.0/20`, TCP `22`
  - AI API: 기본값 `0.0.0.0/0`, TCP `8000`
- AI VM용 고정 외부 IP
- AI VM 서비스 계정
- Secret Manager secrets
  - `${project_name}-ai-auth-token`
  - `${project_name}-ai-hf-token`
- Artifact Registry Docker 저장소
- GitHub Actions 서비스 계정과 OIDC provider

### 사전 준비

- Terraform `>= 1.5.0`
- Google Cloud CLI
- 결제가 활성화된 GCP 프로젝트
- `asia-northeast3-a` 리전/존에서 `g2-standard-4` 사용 가능 quota
- Compute Engine, IAM, Secret Manager, Artifact Registry, IAP, STS, Service Account Credentials 관리 권한
- Application Default Credentials 설정:

```bash
gcloud auth application-default login
gcloud config set project <PROJECT_ID>
```

### 설정

로컬 변수 파일을 생성합니다.

```bash
cp terraform.tfvars.example terraform.tfvars
```

예시:

```hcl
project_name = "isajjim"
project_id   = "knu-2026-agion427"

ai_machine_type = "g2-standard-4"
ai_disk_size_gb = 100
ai_subnet_cidr  = "10.10.0.0/24"

ai_allowed_source_ranges = ["0.0.0.0/0"]
```

개발 환경에서는 `8000` 포트를 `0.0.0.0/0`으로 열어둘 수 있습니다. 운영 환경에서는 백엔드 서버의 고정 egress IP 대역으로 좁히는 것을 권장합니다.

### 적용

```bash
terraform -chdir=terraform/environments/gcp init
terraform -chdir=terraform/environments/gcp validate
terraform -chdir=terraform/environments/gcp plan \
  -var-file=../../../terraform.tfvars
terraform -chdir=terraform/environments/gcp apply \
  -var-file=../../../terraform.tfvars
```

`terraform.tfvars`를 사용하지 않는 경우 변수를 직접 전달할 수 있습니다.

```bash
terraform -chdir=terraform/environments/gcp apply \
  -var='project_id=<PROJECT_ID>' \
  -var='project_name=<PROJECT_NAME>'
```

### 시크릿

Terraform은 Secret Manager secret 리소스만 생성하고, 실제 secret 값은 Terraform state에 저장하지 않습니다.

`apply` 이후 secret 값을 직접 주입합니다.

```bash
printf '%s' '<AUTH_TOKEN>' | gcloud secrets versions add isajjim-ai-auth-token --data-file=-
printf '%s' '<HF_TOKEN>' | gcloud secrets versions add isajjim-ai-hf-token --data-file=-
```

secret 값을 출력하지 않고 version이 생성되었는지만 확인합니다.

```bash
gcloud secrets versions list isajjim-ai-auth-token
gcloud secrets versions list isajjim-ai-hf-token
```

### GitHub Actions 연동

Terraform은 아래 GitHub 저장소와 브랜치를 허용하는 GitHub Actions 서비스 계정과 Workload Identity Provider를 생성합니다.

- 저장소: `FitTruck/boxer-Isajjim`
- 브랜치: `main`

AI 애플리케이션 workflow에서는 Terraform output 값을 사용합니다.

```bash
terraform -chdir=terraform/environments/gcp output
```

주요 output:

- `artifact_registry_url`
- `github_actions_sa_email`
- `workload_identity_provider`
- `ai_instance_name`
- `ai_external_ip`

배포 workflow는 IAP SSH로 VM에 접속한 뒤 Artifact Registry에서 이미지를 pull하고, Secret Manager에서 런타임 secret을 읽어 Docker 컨테이너를 `8000` 포트로 실행합니다.

### VM 접속

SSH는 IAP를 통해서만 허용됩니다.

```bash
gcloud compute ssh isajjim-ai \
  --zone=asia-northeast3-a \
  --tunnel-through-iap
```

VM은 조직 외부 사용자도 콘솔 SSH를 사용할 수 있도록 OS Login을 비활성화하고
메타데이터 기반 SSH 키를 사용합니다. 콘솔과 `gcloud compute ssh`가 추가하는
`ssh-keys` 메타데이터는 Terraform이 삭제하지 않도록 변경 감지에서 제외합니다.

### 운영 확인

시작 스크립트 로그 확인:

```bash
sudo tail -f /var/log/ai-startup-script.log
```

GPU 확인:

```bash
nvidia-smi
sudo docker run --rm --gpus all nvidia/cuda:12.4.1-base-ubuntu22.04 nvidia-smi
```

배포된 컨테이너 확인:

```bash
sudo docker ps
sudo docker logs -f boxer-isajjim
```

포트 점유 확인:

```bash
sudo docker ps --filter "publish=8000"
sudo ss -ltnp 'sport = :8000'
```

### 주의사항

- secret 값은 의도적으로 Terraform 밖에서 관리합니다.
- AI API 방화벽은 개발 편의를 위해 기본값이 전체 CIDR 허용입니다. 운영 전에는 접근 대역을 제한해야 합니다.
- VM 부트 디스크는 `auto_delete = true`로 구성되어 있습니다. VM을 삭제하면 부트 디스크도 함께 삭제됩니다.
