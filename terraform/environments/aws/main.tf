# 콘솔에서 직접 만든 서버를 가져온다. 가져온 뒤에는 남겨 두어도 아무 일도 하지 않는다.
import {
  to = module.compute.aws_instance.backend
  id = var.instance_id
}

module "registry" {
  source          = "../../modules/aws/registry"
  repository_name = var.ecr_repository_name
}

module "compute" {
  source             = "../../modules/aws/compute"
  project_name       = var.project_name
  instance_name      = var.instance_name
  ami_id             = var.ami_id
  instance_type      = var.instance_type
  ecr_repository_arn = module.registry.repository_arn
}

module "github_actions" {
  source             = "../../modules/aws/github_actions"
  project_name       = var.project_name
  github_repository  = var.github_repository
  github_environment = var.github_environment
  instance_arn       = module.compute.instance_arn
  ecr_repository_arn = module.registry.repository_arn
  ecr_repository_url = module.registry.repository_url
  deploy_dir         = var.deploy_dir
  nginx_host         = var.nginx_host
  nginx_aliases      = var.nginx_aliases
}
