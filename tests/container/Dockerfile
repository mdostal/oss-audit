FROM oss-audit-test
USER root
RUN apk add --no-cache python3 py3-yaml shellcheck
COPY . /suite
WORKDIR /suite
ENTRYPOINT ["bash", "tests/container/check.sh"]
