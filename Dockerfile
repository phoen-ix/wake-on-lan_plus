FROM php:8.6.0-apache-trixie

# Install curl for healthcheck and the PHP sockets and mbstring extensions.
# The php 8.6 images no longer build mbstring in (mb_convert_encoding() needs
# it); mbregex, deprecated in 8.6 and unused here, stays out.
RUN apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*
RUN docker-php-ext-configure mbstring --disable-mbregex && docker-php-ext-install sockets mbstring

# The production php.ini: PHP warnings go to the log (docker logs), never into a
# response (they carry server paths, and the page shows error responses as text).
RUN mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"

# The .htaccess files need no extra Apache setup: the base image's
# docker-php.conf already sets AllowOverride All for /var/www/.

# Copy application files
COPY index.php /var/www/html/index.php
COPY includes/ /var/www/html/includes/
COPY assets/ /var/www/html/assets/
COPY .htaccess /var/www/html/.htaccess

# Remove default index.html
RUN rm -f /var/www/html/index.html

# config.json and its backups, outside the web root (the entrypoint creates the
# directory; docker-compose.yml mounts ./volume/config/ there)
ENV WOL_CONFIG_DIR=/data

# Copy the entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Use the entrypoint script
ENTRYPOINT ["/entrypoint.sh"]

# Healthcheck: verify Apache is responding. A static file, because index.php
# answers 401 to a probe without credentials when Basic Auth is on.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD curl -fso /dev/null http://127.0.0.1/assets/style.css || exit 1

# Expose Apache
EXPOSE 80

# Start Apache in the foreground
CMD ["apache2-foreground"]
