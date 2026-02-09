
terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "7.18.0"
    }
  }
}

variable "project_id" {
  type = string
}

variable "project_region" {
  type    = string
  default = "us-central1"
}

variable "project_zone" {
  type    = string
  default = "us-central1-a"
}

provider "google" {
  project = var.project_id
  region  = var.project_region
}

resource "google_project_service" "artifact_registry" {
  project                    = var.project_id
  service                    = "artifactregistry.googleapis.com"
  disable_dependent_services = true
}

resource "google_project_service" "cloud_run" {
  project                    = var.project_id
  service                    = "run.googleapis.com"
  disable_dependent_services = true
}

resource "google_project_service" "compute" {
  project                    = var.project_id
  service                    = "compute.googleapis.com"
  disable_dependent_services = true
}

resource "google_artifact_registry_repository" "static-site-repo" {
  location      = var.project_region
  repository_id = "static-site-app-image-registry"
  description   = "Image Registry for Static Website"
  format        = "DOCKER"

  vulnerability_scanning_config {
    enablement_config = "INHERITED"
  }

  cleanup_policies {
    id     = "keep-recent-revisions"
    action = "KEEP"
    most_recent_versions {
      keep_count = 3
    }
  }

  depends_on = [google_project_service.artifact_registry, google_project_service.compute]
}

resource "local_file" "build-images" {
  filename        = "build-images.sh"
  file_permission = 0700
  content         = <<-EOF
    #!/bin/sh
    set -e
    IMAGE_TAG=$(TZ=UTC date '+%Y%m%dUTC%H%M')
    docker image build . --platform=linux/amd64 --no-cache -f Containerfile.static-content -t ${google_artifact_registry_repository.static-site-repo.registry_uri}/static-content:$${IMAGE_TAG}
    docker image build . --platform=linux/amd64 --no-cache -f Containerfile.static-content -t ${google_artifact_registry_repository.static-site-repo.registry_uri}/static-content:latest
    docker image push ${google_artifact_registry_repository.static-site-repo.registry_uri}/static-content:$${IMAGE_TAG}
    docker image push ${google_artifact_registry_repository.static-site-repo.registry_uri}/static-content:latest

    docker image build . --platform=linux/amd64 --no-cache -f Containerfile.reverse-proxy -t ${google_artifact_registry_repository.static-site-repo.registry_uri}/reverse-proxy:$${IMAGE_TAG}
    docker image build . --platform=linux/amd64 --no-cache -f Containerfile.reverse-proxy -t ${google_artifact_registry_repository.static-site-repo.registry_uri}/reverse-proxy:latest
    docker image push ${google_artifact_registry_repository.static-site-repo.registry_uri}/reverse-proxy:$${IMAGE_TAG}
    docker image push ${google_artifact_registry_repository.static-site-repo.registry_uri}/reverse-proxy:latest

    docker image build . --platform=linux/amd64 --no-cache -f Containerfile.oauth-proxy -t ${google_artifact_registry_repository.static-site-repo.registry_uri}/oauth-proxy:$${IMAGE_TAG}
    docker image build . --platform=linux/amd64 --no-cache -f Containerfile.oauth-proxy -t ${google_artifact_registry_repository.static-site-repo.registry_uri}/oauth-proxy:latest
    docker image push ${google_artifact_registry_repository.static-site-repo.registry_uri}/oauth-proxy:$${IMAGE_TAG}
    docker image push ${google_artifact_registry_repository.static-site-repo.registry_uri}/oauth-proxy:latest
    EOF
}

resource "google_compute_network" "static-site-net" {
  name = "static-site-vpc"
}

resource "google_compute_subnetwork" "static-site-subnet" {
  name          = "static-site-subnet"
  ip_cidr_range = "10.2.0.0/16"
  region        = var.project_region
  network       = google_compute_network.static-site-net.id
}

resource "google_cloud_run_v2_service" "static-site-content" {
  name                = "static-site-content"
  location            = var.project_region
  deletion_protection = false
  ingress             = "INGRESS_TRAFFIC_ALL"

  template {
    health_check_disabled = true
    containers {
      image = "${google_artifact_registry_repository.static-site-repo.registry_uri}/static-content"
      env {
        name  = "NGINX_PORT"
        value = 8080
      }
    }

    vpc_access {
      network_interfaces {
        network    = google_compute_network.static-site-net.name
        subnetwork = google_compute_subnetwork.static-site-subnet.name
      }
    }
  }

  depends_on = [google_project_service.cloud_run]
}

data "google_iam_policy" "static-content-access" {
  binding {
    role    = "roles/run.invoker"
    members = ["allUsers"]
  }
}

resource "google_cloud_run_service_iam_policy" "static-content-iam" {
  location    = google_cloud_run_v2_service.static-site-content.location
  service     = google_cloud_run_v2_service.static-site-content.name
  policy_data = data.google_iam_policy.static-content-access.policy_data
}

