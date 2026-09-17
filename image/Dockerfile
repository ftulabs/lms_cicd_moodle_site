# Moodle site image. Build context = this directory with the Moodle tree from
# lms_source_moodle checked out at ./src (the workflow does that).
FROM php:8.3-apache

# Extensions loaded on the production VM. xmlrpc and mcrypt are
# loaded there too but are PECL-only here and unused (mnet off, no mcrypt path in 4.4).
RUN apt-get update -qq && apt-get install -yq --no-install-recommends \
        libzip-dev libpng-dev libjpeg62-turbo-dev libfreetype6-dev \
        libxml2-dev libicu-dev libonig-dev libbz2-dev libldap2-dev \
        libtidy-dev libxslt1-dev default-mysql-client \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j"$(nproc)" \
        gd intl mysqli pdo_mysql opcache soap zip exif bcmath \
        bz2 calendar ldap pcntl sockets tidy xsl \
    && rm -rf /var/lib/apt/lists/*

# Start from the production php.ini like Ubuntu does on the VM. Without it PHP's
# compiled defaults apply, including short_open_tag=On, which breaks plugins whose
# files start with an <?xml declaration (qformat_aipdf/version.php).
RUN cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && { \
        echo 'max_input_vars=5000'; \
        echo 'memory_limit=1024M'; \
        echo 'upload_max_filesize=2M'; \
        echo 'post_max_size=8M'; \
        echo 'max_execution_time=3600'; \
    } > "$PHP_INI_DIR/conf.d/moodle.ini" \
    && a2enmod rewrite

COPY moodle-vhost.conf /etc/apache2/sites-available/000-default.conf
COPY --chown=www-data:www-data src/ /var/www/html/
RUN rm -f /var/www/html/config.php
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh \
    && php -r 'exit(ini_get("short_open_tag") ? 1 : 0);'
EXPOSE 80
CMD ["/entrypoint.sh"]
