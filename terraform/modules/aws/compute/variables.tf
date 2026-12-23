variable "project_name" {
  description = "리소스 명명 접두사"
  type        = string
}

variable "instance_name" {
  description = "백엔드 서버 Name 태그"
  type        = string
}

variable "ami_id" {
  description = "백엔드 서버를 만들 때 쓴 AMI ID"
  type        = string
}

variable "instance_type" {
  description = "백엔드 서버 인스턴스 타입"
  type        = string
}

variable "ecr_repository_arn" {
  description = "서버가 이미지를 받을 ECR 저장소 ARN (registry 모듈 output)"
  type        = string
}
