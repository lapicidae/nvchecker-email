#!/bin/bash
#
# Build the nvchecker-email Docker image locally with OCI build arguments.
#
# Usage:
#   ./build.sh [docker build args...]
#
# Examples:
#   ./build.sh
#   ./build.sh --no-cache
#   imageTag=my-nvchecker ./build.sh --progress=plain

# -----------------------------------------------------------------------------
# Global Constants
# -----------------------------------------------------------------------------

readonly IMAGE_TAG="${imageTag:-nvchecker-email}"

# -----------------------------------------------------------------------------
# Execution
# -----------------------------------------------------------------------------

nvc_version="$(docker run --rm alpine:latest sh -c "apk update --no-progress --quiet && apk info nvchecker | head -n 1 | cut -d - -f 2 | tr -d '\n'")"
date_time="$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
nvc_revision="$(git ls-remote -t 'https://github.com/lilydjwg/nvchecker.git' "v${nvc_version}" | cut -f 1)"
base_digest="$(docker image pull alpine:latest | grep -i digest | cut -d ' ' -f 2)"

docker build \
	--tag "${IMAGE_TAG}" \
	--build-arg baseDigest="${base_digest}" \
	--build-arg dateTime="${date_time}" \
	--build-arg nvcRevision="${nvc_revision}" \
	--build-arg nvcVersion="${nvc_version}" \
	"$@" \
	.

# vim: ts=4 sw=4 noet:
# kate: space-indent off; indent-width 4; mixed-indent off;
