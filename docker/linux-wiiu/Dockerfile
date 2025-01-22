FROM debian:bookworm-slim
RUN apt -y update && apt -y upgrade && \
	apt install -y --no-install-recommends \
		gcc-powerpc-linux-gnu \
		make \
		bc \
		bison \
		flex \
		libssl-dev \
		libncurses5-dev \
		gcc \
		git \
		cpio \
		fakeroot \
		build-essential \
		dpkg-dev \
		kmod \
	&& \
	rm -rf /var/lib/apt/lists/

ENV LINUXMK="ARCH=powerpc CROSS_COMPILE=powerpc-linux-gnu- CROSS32_COMPILE=powerpc-linux-gnu-"

# Bump this comment to force a rebuild - 1
