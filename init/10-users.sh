#!/bin/sh
# Runs once on first initialisation: application user and the MaxScale monitor/service user.
# Use alphanumeric passwords (they are placed inside SQL strings).
mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" <<SQL
CREATE DATABASE IF NOT EXISTS sample;
CREATE USER IF NOT EXISTS 'app'@'%' IDENTIFIED BY '$APP_PASSWORD';
GRANT ALL ON sample.* TO 'app'@'%';
CREATE USER IF NOT EXISTS 'maxscale'@'%' IDENTIFIED BY '$MAXSCALE_PASSWORD';
GRANT SELECT ON mysql.* TO 'maxscale'@'%';
GRANT SHOW DATABASES, REPLICATION CLIENT ON *.* TO 'maxscale'@'%';
SQL
