terraform {
  required_version = ">= 1.7.0"

  required_providers {
    chainguard = {
      source  = "chainguard-dev/chainguard"
      version = "~> 0.6.7"
    }
  }
}
