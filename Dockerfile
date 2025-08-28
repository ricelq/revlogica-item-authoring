# =====================================
# This file is part of the CodeDev project
# Author: Ricel Quispe
# =====================================

# Dockerfile


# ---------- Omeka S latest ----------
FROM php:8.2-apache AS omeka-with-config

# Install PHP deps + tools (incl. envsubst via gettext-base, unzip, curl)
RUN apt-get update && apt-get install -y \
        unzip \
        libpng-dev \
        libjpeg-dev \
        libfreetype6-dev \
        libzip-dev \
        libxml2-dev \
        libonig-dev \
        curl \
        gettext-base \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install pdo pdo_mysql gd zip xml mbstring \
    && rm -rf /var/lib/apt/lists/*

# Get latest Omeka S and place directly into /var/www/html
RUN set -eux; \
  LATEST_URL="$(curl -s https://api.github.com/repos/omeka/omeka-s/releases/latest \
    | grep browser_download_url | grep '\.zip' | cut -d '"' -f 4)"; \
  echo "Downloading $LATEST_URL"; \
  curl -L -o /tmp/omeka-s.zip "$LATEST_URL"; \
  unzip -q /tmp/omeka-s.zip -d /tmp; \
  cp -a /tmp/omeka-s/. /var/www/html/; \
  rm -rf /tmp/omeka-s /tmp/omeka-s.zip; \
  chown -R www-data:www-data /var/www/html

# Apache: quiet ServerName warning, enable modules, allow .htaccess, ensure index.php
RUN set -eux; \
  printf "ServerName localhost\n" >/etc/apache2/conf-available/servername.conf; \
  a2enconf servername; \
  a2enmod rewrite dir; \
  sed -i '/<Directory \/var\/www\/>/,/<\/Directory>/ s/AllowOverride None/AllowOverride All/' /etc/apache2/apache2.conf; \
  sed -i 's/DirectoryIndex .*/DirectoryIndex index.php index.html index.cgi index.pl index.xhtml index.htm/' /etc/apache2/mods-available/dir.conf

# Keep the DB config template in the image (no build-time substitution)
COPY omeka-s-config/database.ini /etc/omeka/database.ini.template

# Provide sensible defaults; real values come from docker-compose env at runtime
ENV OMEKA_DB_HOST=mariadb \
    OMEKA_DB_PORT=3306

# Generate database.ini from env at container start, then start Apache
# (No external script file; inline command only)
CMD ["sh","-lc","envsubst < /etc/omeka/database.ini.template > /var/www/html/config/database.ini && chown www-data:www-data /var/www/html/config/database.ini && exec apache2-foreground"]
