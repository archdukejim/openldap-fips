# OpenLDAP FIPS Container

This repository provides a `Dockerfile`, `docker-compose.yml`, and `entrypoint.sh` to build and run a FIPS-compliant OpenLDAP server container based on the Red Hat Universal Base Image (UBI) 9.

## Overview
Due to the deprecation of the `openldap-servers` package in standard RHEL/UBI 8 and newer, this container builds OpenLDAP directly from latest stable source and dynamically links it to the FIPS-validated OpenSSL libraries provided by the Red Hat UBI 9.

## Prerequisites
- Docker Engine for building and running (`docker compose` needed as well).

## Building and Running
To build the container image and deploy the OpenLDAP service, run:
```bash
docker compose up -d --build
```
This will build a multi-stage Docker container resulting in a minimal, secure UBI 9 runtime. 

## FIPS Compliance
- **Cryptography Base**: It uses system OpenSSL (`/usr/lib64/libssl.so`) provided by UBI 9, which is intrinsically aware of the OS FIPS mode and will conform to its restrictions.
- **TLS Configuration**: The initialization script (`entrypoint.sh`) dynamically generates a secure self-signed certificate (RSA 3072, SHA-256 algorithm) if no custom certificate is mounted into `/opt/openldap/etc/certs`.
- **TLS Enforcement**: By default, `slapd.conf` sets `security tls=1`, prohibiting plaintext binds and enforcing TLS.

## Testing FIPS Conformance
To ensure that FIPS approved ciphers are properly functioning and limiting connections:
1. Shell into the running container to observe linked libraries:
   ```bash
   docker exec -it openldap_fips bash
   ldd /opt/openldap/libexec/slapd
   ```
2. Verify TLS connections matching FIPS parameters using `openssl s_client`:
   ```bash
   openssl s_client -connect localhost:636 -tls1_2
   ```

## Configuration 
You can customize the deployment through environment variables in `docker-compose.yml`:
- `LDAP_DOMAIN` : Defines the base DN (default `example.com` -> `dc=example,dc=com`)
- `LDAP_ORGANIZATION` : Name of the Organization
- `LDAP_ADMIN_PASSWORD` : Admin user's password mapping to `cn=admin,BaseDN`
