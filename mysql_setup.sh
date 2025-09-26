#!/usr/bin/env bash
set -euo pipefail

# Usage: ./mysql_setup.sh [path/to/mysqlsampledatabase.sql]
# If no path is provided, defaults to ./mysqlsampledatabase.sql in the current directory.

SQL_FILE="${1:-$PWD/mysqlsampledatabase.sql}"
if [ ! -f "$SQL_FILE" ]; then
  echo "SQL file not found: $SQL_FILE" >&2
  exit 1
fi

# Require Homebrew
if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew is required to install MySQL. Please install Homebrew from https://brew.sh" >&2
  exit 1
fi

# Install MySQL if missing
if ! command -v mysql >/dev/null 2>&1; then
  echo "Installing MySQL via Homebrew..."
  brew install mysql
fi

echo "Starting MySQL service..."
brew services start mysql >/dev/null || true

# Resolve mysql binaries (prefer PATH, then common Homebrew path)
MYSQL_BIN="$(command -v mysql || true)"
MYSQLADMIN_BIN="$(command -v mysqladmin || true)"
if [ -z "$MYSQL_BIN" ]; then
  if [ -x "/opt/homebrew/bin/mysql" ]; then
    MYSQL_BIN="/opt/homebrew/bin/mysql"
  elif [ -x "/usr/local/bin/mysql" ]; then
    MYSQL_BIN="/usr/local/bin/mysql"
  else
    echo "mysql binary not found in PATH or common locations." >&2
    exit 1
  fi
fi
if [ -z "$MYSQLADMIN_BIN" ]; then
  if [ -x "/opt/homebrew/bin/mysqladmin" ]; then
    MYSQLADMIN_BIN="/opt/homebrew/bin/mysqladmin"
  elif [ -x "/usr/local/bin/mysqladmin" ]; then
    MYSQLADMIN_BIN="/usr/local/bin/mysqladmin"
  else
    echo "mysqladmin binary not found in PATH or common locations." >&2
    exit 1
  fi
fi

echo "Waiting for MySQL to be ready on 127.0.0.1:3306..."
for i in {1..60}; do
  if "$MYSQLADMIN_BIN" --protocol=TCP -h127.0.0.1 -uroot ping >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

echo "Creating database and users..."
"$MYSQL_BIN" --protocol=TCP -h127.0.0.1 -uroot <<'SQL'
CREATE DATABASE IF NOT EXISTS classicmodels;
CREATE USER IF NOT EXISTS 'demo'@'localhost' IDENTIFIED BY 'demo';
CREATE USER IF NOT EXISTS 'demo'@'127.0.0.1' IDENTIFIED BY 'demo';
GRANT ALL PRIVILEGES ON classicmodels.* TO 'demo'@'localhost';
GRANT ALL PRIVILEGES ON classicmodels.* TO 'demo'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL

echo "Importing data from $SQL_FILE ..."
"$MYSQL_BIN" --protocol=TCP -h127.0.0.1 -udemo -pdemo classicmodels < "$SQL_FILE"

echo "IMPORT_OK: classicmodels is ready at mysql://demo:demo@127.0.0.1/classicmodels"


