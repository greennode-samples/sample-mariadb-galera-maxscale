ARG MARIADB_IMAGE=mariadb:11.4
FROM ${MARIADB_IMAGE}

# Galera provider + tools used by the rsync state transfer. Safe if already present.
RUN apt-get update \
 && apt-get install -y --no-install-recommends galera-4 rsync lsof procps \
 && rm -rf /var/lib/apt/lists/* \
 && test -f /usr/lib/galera/libgalera_smm.so
