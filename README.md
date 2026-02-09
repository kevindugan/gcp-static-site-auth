# GCP Static Site with Authentication

`.env` file

```sh
TF_VAR_project_id=<project_id>

OAUTH2_PROXY_CLIENT_ID=<auth-client-id>
OAUTH2_PROXY_CLIENT_SECRET=<auth-client-secret>
OAUTH2_PROXY_COOKIE_SECRET=<generated-secret>
```

```sh
head -c 32 /dev/random | base64
```

## Terraform Environment Vars

```sh
# GCP Project
TF_VAR_project_id=<gcp-project-id>
```

## GCP Setup

Creating a new GCP Project for this to live

```sh
# Authenticate and create new project
gcloud auth login
gcloud projects create <unique-project-id> --no-enable-cloud-apis --name "Project Name"
gcloud auth application-default login
gcloud auth application-default set-quota-project <unique-project-id>

# Link new project to billing account
gcloud billing accounts list
gcloud billing projects link <unique-project-id> --billing-account=<billing-account-id>
gcloud billing projects list --billing-account=<billing-account-id>
```

```sh
# Google Cloud Image Auth
gcloud auth configure-docker <region>-docker.pkg.dev
```

