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

