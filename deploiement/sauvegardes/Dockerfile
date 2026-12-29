# Même version majeure que le service postgres : pg_dump doit la connaître.
FROM postgres:18-alpine
RUN apk add --no-cache age
COPY sauvegarder.sh restaurer.sh chaque-jour.sh essai.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/*.sh
ENTRYPOINT []
CMD ["chaque-jour.sh"]
