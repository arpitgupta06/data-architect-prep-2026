# Kafka Connect with two kinds of connector:
#   source: Debezium Postgres (already in the base image)
#   sink:   Aiven S3 sink (added here; Apache 2.0 licence)
#
# Multi-stage: the download and unpacking happen in "fetch". Only the unpacked plugin is copied into the
# final image, so the .tar never becomes one of its layers.

ARG DEBEZIUM_IMAGE=quay.io/debezium/connect:3.0

FROM alpine:3.22 AS fetch
ARG S3_SINK_VERSION=3.4.6
# The build stops if the file isn't byte-for-byte the one that was tested. Change both ARGs together.
ARG S3_SINK_SHA256=8264faba52cbac9f7703112448daf705cf8217ebc5b5a1d1a5d0603de129f828
ADD --checksum=sha256:${S3_SINK_SHA256} \
    https://github.com/Aiven-Open/cloud-storage-connectors-for-apache-kafka/releases/download/v${S3_SINK_VERSION}/s3-sink-connector-for-apache-kafka-${S3_SINK_VERSION}.tar \
    /tmp/s3-sink.tar
RUN mkdir -p /plugins/s3-sink && tar -xf /tmp/s3-sink.tar -C /plugins/s3-sink --strip-components=1

FROM ${DEBEZIUM_IMAGE}
# /kafka/connect is Connect's plugin path: one folder per plugin keeps their libraries apart.
COPY --from=fetch /plugins/s3-sink /kafka/connect/s3-sink
