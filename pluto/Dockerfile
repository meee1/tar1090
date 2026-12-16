# official image via the public ECR mirror: Docker Hub rate-limits CI runners
FROM public.ecr.aws/docker/library/ubuntu:24.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        build-essential gcc-arm-linux-gnueabihf libc6-dev-armhf-cross binutils-arm-linux-gnueabihf \
        cmake git make pkg-config bzip2 xz-utils bc file \
        u-boot-tools device-tree-compiler cpio gzip curl unzip ca-certificates \
    && rm -rf /var/lib/apt/lists/*
