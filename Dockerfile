# Dependency version lives here; no package or image is published by this repo.
FROM ghcr.io/gitleaks/gitleaks:v8.30.1
RUN apk add --no-cache jq ripgrep
COPY bin /opt/oss-audit/bin
COPY lib /opt/oss-audit/lib
COPY integrations /opt/oss-audit/integrations
ENTRYPOINT ["/opt/oss-audit/integrations/entrypoint.sh"]
CMD ["."]
