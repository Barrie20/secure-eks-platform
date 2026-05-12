# Remote state backend. Created by `make tf-bootstrap`.
terraform {
  backend "s3" {
    bucket         = "ACCOUNT_ID-us-east-1-secure-eks-platform-tfstate"
    key            = "dev/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "secure-eks-platform-tflock"
    encrypt        = true
  }
}
