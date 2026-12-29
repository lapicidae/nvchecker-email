FROM alpine:latest

ARG USERNAME=nvchk \
    GROUPNAME=$USERNAME \
    PUID=1000 \
    PGID=$PUID

ENV TZ="UTC" \
    PYTHONDONTWRITEBYTECODE="1"

RUN echo "**** install base runtime packages ****" && \
    apk add --no-cache --upgrade \
      bash \
      git \
      gzip \
      py3-awesomeversion \
      py3-lxml \
      py3-packaging \
      python3 \
      shadow \
      su-exec \
      supercronic \
      tini \
      tzdata \
      '!pyc' && \
    echo "*********** set timezone *********" && \
    ln -sf "/usr/share/zoneinfo/${TZ}" /etc/localtime && \
    echo "${TZ}" > /etc/timezone && \
    echo "******* add group and user *******" && \
    addgroup -g "${PGID}" "${GROUPNAME}" && \
    adduser -D -G "${GROUPNAME}" -u "${PUID}" -h /nvchecker "${USERNAME}" && \
    echo "************* cleanup ************" && \
    rm -rf /var/cache/apk/*

RUN echo "**** install nvchecker ****" && \
    apk add --no-cache --upgrade nvchecker '!pyc' && \
    rm -rf /var/cache/apk/*

COPY --chmod=755 root/usr/local/bin/ /usr/local/bin/
COPY root/defaults/ /defaults/
RUN ln -s /usr/local/bin/docker-entrypoint.sh /docker-entrypoint

WORKDIR /nvchecker

ARG authors="A. Hemmerle <github.com/lapicidae>" \
    baseDigest \
    dateTime \
    nvcRevision \
    nvcVersion

LABEL org.opencontainers.image.authors="${authors}" \
      org.opencontainers.image.base.digest="${baseDigest}" \
      org.opencontainers.image.base.name="docker.io/library/alpine:latest" \
      org.opencontainers.image.created="${dateTime}" \
      org.opencontainers.image.description="new version checker (nvchecker) checks whether a new version of a software has been released and then notifies you by e-mail" \
      org.opencontainers.image.documentation="https://github.com/lapicidae/nvchecker-email/blob/master/README.md" \
      org.opencontainers.image.licenses="MIT AND GPL-2.0-or-later AND GPL-3.0-or-later" \
      org.opencontainers.image.revision="${nvcRevision}" \
      org.opencontainers.image.source="https://github.com/lapicidae/nvchecker-email" \
      org.opencontainers.image.title="nvchecker email" \
      org.opencontainers.image.url="https://github.com/lapicidae/nvchecker-email/blob/master/README.md" \
      org.opencontainers.image.version="${nvcVersion}"

VOLUME ["/nvchecker"]

HEALTHCHECK --interval=20s --timeout=3s \
    CMD ps aux | grep '[s]upercronic' || exit 1

ENTRYPOINT ["/sbin/tini", "--", "/docker-entrypoint"]
CMD ["supercronic", "-no-reap", "-quiet", "-passthrough-logs", "/run/nvchk-cron"]
