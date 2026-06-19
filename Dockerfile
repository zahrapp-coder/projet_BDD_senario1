FROM gvenzl/oracle-xe:21-slim-faststart

ENV ORACLE_PASSWORD=admin
ENV APP_USER=eshop
ENV APP_USER_PASSWORD=1111

RUN mkdir -p /opt/oracle/logs

COPY ./scripts/globalSit/*.sql /container-entrypoint-initdb.d/

EXPOSE 1521 5500