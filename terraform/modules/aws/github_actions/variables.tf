variable "project_name" {
  description = "리소스 명명 접두사"
  type        = string
}

variable "github_repository" {
  description = "GitHub repository (owner/repo)"
  type        = string
}

variable "github_environment" {
  description = "배포를 허용할 GitHub environment 이름"
  type        = string
}

variable "instance_arn" {
  description = "배포할 서버 ARN (compute 모듈 output)"
  type        = string
}

variable "ecr_repository_arn" {
  description = "이미지를 올릴 ECR 저장소 ARN (registry 모듈 output)"
  type        = string
}

variable "ecr_repository_url" {
  description = "이미지를 올릴 ECR 저장소 URL (registry 모듈 output)"
  type        = string
}

variable "deploy_dir" {
  description = "서버의 배포 폴더 절대 경로"
  type        = string
}

variable "nginx_host" {
  description = "API 도메인"
  type        = string
}

variable "nginx_aliases" {
  description = "API에 함께 쓰는 추가 도메인 목록"
  type        = list(string)
}
