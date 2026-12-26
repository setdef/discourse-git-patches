# The image that bin/build-site builds the documentation site in: Git, and the
# app of the release of RDoculous that .github/workflows/docs.yml publishes
# with, which bin/build-site gives as VERSION.
FROM docker.io/library/buildpack-deps:noble-scm@sha256:d7b746095ec84f1113d5015af81d200d0cd383fa70b65417fb088f3e70f68377

ARG VERSION
RUN set -eu; cd /tmp; \
    release="https://github.com/setdef/RDoculous/releases/download/v${VERSION}"; \
    archive="rdoculous-$(uname -m)-linux.tar.gz"; \
    curl --fail --silent --show-error --location --max-time 300 \
      --remote-name "${release}/${archive}" --remote-name "${release}/SHA256SUMS"; \
    sha256sum --check --ignore-missing SHA256SUMS; \
    mkdir /opt/rdoculous; \
    tar -xzf "${archive}" -C /opt/rdoculous --strip-components 1; \
    rm "${archive}" SHA256SUMS

# Builds what /input holds, and writes the site to standard output as a tar
# archive, so that no file on the host belongs to the container's user.
CMD ["bash", "-euc", "git -c advice.detachedHead=false clone -q /input/repo.bundle /tmp/project && cd /tmp/project && /opt/rdoculous/rdoculous build --config /input/config.kdl --output /tmp/site >&2 && tar -C /tmp/site -cf - ."]
