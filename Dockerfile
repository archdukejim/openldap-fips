# Stage 1: Build OpenLDAP from source
FROM registry.access.redhat.com/ubi9/ubi:latest AS builder

ENV OPENLDAP_VERSION=2.6.13

# Install dependencies required for building OpenLDAP
RUN dnf install -y \
    gcc \
    make \
    gzip \
    tar \
    wget \
    openssl-devel \
    cyrus-sasl-devel \
    groff \
    libtool \
    && dnf clean all

# Download and extract OpenLDAP
WORKDIR /usr/local/src
RUN wget ftp://ftp.openldap.org/pub/OpenLDAP/openldap-release/openldap-${OPENLDAP_VERSION}.tgz && \
    tar -xzf openldap-${OPENLDAP_VERSION}.tgz

WORKDIR /usr/local/src/openldap-${OPENLDAP_VERSION}

# Configure, compile, and install OpenLDAP against system FIPS-compliant OpenSSL
RUN ./configure \
    --prefix=/opt/openldap \
    --sysconfdir=/opt/openldap/etc \
    --enable-slapd \
    --enable-dynamic \
    --enable-modules \
    --enable-rlookups \
    --with-tls=openssl \
    --with-cyrus-sasl \
    --enable-crypt \
    --enable-spasswd \
    --enable-bdb=no \
    --enable-hdb=no \
    --enable-mdb=yes \
    --enable-monitor=yes \
    && make depend \
    && make \
    && make install

# Stage 2: Create the minimal secure runtime container
FROM registry.access.redhat.com/ubi9/ubi-minimal:latest

# Install runtime dependencies required by dynamically linked OpenLDAP (OpenSSL & SASL)
RUN microdnf install -y \
    openssl \
    cyrus-sasl \
    glibc \
    && microdnf clean all

# Copy the compiled binaries from the builder stage
COPY --from=builder /opt/openldap /opt/openldap

# Create the unprivileged ldap user and group
RUN groupadd -r ldap -g 1001 && \
    useradd -r -g ldap -u 1001 -d /opt/openldap/var/openldap-data -s /sbin/nologin -c "OpenLDAP User" ldap

# Setup directories with correct permissions for the unprivileged user
RUN mkdir -p /opt/openldap/var/run && \
    mkdir -p /opt/openldap/var/openldap-data && \
    mkdir -p /opt/openldap/etc/slapd.d && \
    mkdir -p /opt/openldap/etc/certs && \
    chown -R ldap:ldap /opt/openldap/var && \
    chown -R ldap:ldap /opt/openldap/etc

# Add OpenLDAP binaries to PATH
ENV PATH="/opt/openldap/bin:/opt/openldap/sbin:/opt/openldap/libexec:${PATH}"

# Copy the entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Expose LDAP and LDAPS ports
EXPOSE 389 636

# Run as the unprivileged ldap user
USER ldap

# Set the entrypoint
ENTRYPOINT ["/entrypoint.sh"]

# Default command to run slapd
CMD ["slapd", "-h", "ldap:/// ldaps:///", "-d", "32768"]
