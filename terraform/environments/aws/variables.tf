variable "project_name" {
  description = "프로젝트 이름 (리소스 명명 접두사)"
  type        = string
  default     = "isajjim"
}

variable "region" {
  description = "AWS 리전"
  type        = string
  default     = "ap-northeast-2"
}

variable "instance_id" {
  description = "가져올 백엔드 서버 EC2 인스턴스 ID"
  type        = string
  default     = "i-071db18d23670d590"
}

variable "instance_name" {
  description = "백엔드 서버 Name 태그"
  type        = string
  default     = "isajjim-ai"
}

variable "ami_id" {
  description = "백엔드 서버를 만들 때 쓴 AMI ID"
  type        = string
  default     = "ami-08e4ac0105ca82311"
}

variable "instance_type" {
  description = "백엔드 서버 인스턴스 타입 (바꾸면 서버가 재시작된다)"
  type        = string
  default     = "t4g.small"
}

variable "ecr_repository_name" {
  description = "백엔드 Docker 이미지용 ECR 저장소 이름"
  type        = string
  default     = "isajjim-backend"
}

variable "github_repository" {
  description = "배포를 허용할 GitHub repository (owner/repo, 대소문자 구분)"
  type        = string
  default     = "FitTruck/Isajjim-Backend"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository는 owner/repo 형식이어야 합니다."
  }
}

variable "github_environment" {
  description = "배포를 허용할 GitHub environment 이름"
  type        = string
  default     = "dev"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+$", var.github_environment))
    error_message = "github_environment에는 영문, 숫자, _, ., -만 쓸 수 있습니다."
  }
}

variable "deploy_dir" {
  description = "서버의 배포 폴더 절대 경로"
  type        = string
  default     = "/home/ubuntu/isajjim"

  validation {
    condition     = can(regex("^/[A-Za-z0-9_./-]+$", var.deploy_dir))
    error_message = "deploy_dir은 영문, 숫자, _, ., /, -로 된 절대 경로여야 합니다."
  }
}

variable "nginx_host" {
  description = "API 도메인 (인증서 폴더 이름과 같아야 한다)"
  type        = string
  default     = "isajjim-api.kro.kr"

  validation {
    condition     = can(regex("^[A-Za-z0-9.-]+$", var.nginx_host))
    error_message = "nginx_host는 도메인 이름이어야 합니다."
  }
}

variable "nginx_aliases" {
  description = "API에 함께 쓰는 추가 도메인 목록"
  type        = list(string)
  default     = ["api.isajjim.kro.kr"]

  validation {
    condition     = alltrue([for name in var.nginx_aliases : can(regex("^[A-Za-z0-9.-]+$", name))])
    error_message = "nginx_aliases는 도메인 이름 목록이어야 합니다."
  }
}
