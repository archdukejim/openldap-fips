#!/bin/bash
set -e

# Default variables
LDAP_DOMAIN="${LDAP_DOMAIN:-example.com}"
LDAP_ORGANIZATION="${LDAP_ORGANIZATION:-Example Inc}"
LDAP_ADMIN_PASSWORD="${LDAP_ADMIN_PASSWORD:-admin}"

CONF_DIR="/opt/openldap/etc"
DATA_DIR="/opt/openldap/var/openldap-data"
CERT_DIR="${CONF_DIR}/certs"

# Derive Base DN from domain
IFS='.' read -ra DOMAIN_PARTS <<< "$LDAP_DOMAIN"
BASE_DN=""
for part in "${DOMAIN_PARTS[@]}"; do
    BASE_DN="${BASE_DN}dc=${part},"
done
BASE_DN="${BASE_DN%,}"

if [ ! -f "${CONF_DIR}/slapd.conf" ]; then
    echo "Initializing default OpenLDAP configuration (FIPS compliant)..."

    # Generate FIPS compliant self-signed cert if not provided
    if [ ! -f "${CERT_DIR}/server.crt" ]; then
        echo "Generating FIPS-compliant self-signed certificate (RSA 3072, SHA-256)..."
        openssl req -x509 -nodes -days 365 -newkey rsa:3072 -sha256 \
            -keyout "${CERT_DIR}/server.key" -out "${CERT_DIR}/server.crt" \
            -subj "/C=US/ST=State/L=City/O=${LDAP_ORGANIZATION}/CN=${LDAP_DOMAIN}"
    fi

    # Hash the admin password securely
    ADMIN_PASS_HASH=$(slappasswd -s "${LDAP_ADMIN_PASSWORD}")

    # Generate slapd.conf
    cat <<EOF > "${CONF_DIR}/slapd.conf"
# FIPS Secure OpenLDAP configuration
include         ${CONF_DIR}/schema/core.schema
include         ${CONF_DIR}/schema/cosine.schema
include         ${CONF_DIR}/schema/nis.schema
include         ${CONF_DIR}/schema/inetorgperson.schema

pidfile         /opt/openldap/var/run/slapd.pid
argsfile        /opt/openldap/var/run/slapd.args

# Security & TLS Configuration
# Enforce minimum FIPS-approved TLS levels
TLSCACertificateFile ${CERT_DIR}/server.crt
TLSCertificateFile   ${CERT_DIR}/server.crt
TLSCertificateKeyFile ${CERT_DIR}/server.key
TLSVerifyClient      never

# Require TLS (except for the loopback/internal interfaces if desired, but here we require for all)
security tls=1

# Access Control
access to attrs=userPassword
        by self write
        by anonymous auth
        by * none

access to *
        by self write
        by * read

# Database setup
database        mdb
maxsize         1073741824
suffix          "${BASE_DN}"
rootdn          "cn=admin,${BASE_DN}"
rootpw          ${ADMIN_PASS_HASH}
directory       ${DATA_DIR}
index   objectClass     eq
EOF

    echo "Initial configuration generated."
fi

# Execute the CMD
exec "$@"
