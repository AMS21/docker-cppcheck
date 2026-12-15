FROM debian:stable-slim AS builder

ARG VERSION=main

ENV DEBIAN_FRONTEND=noninteractive
ENV PCRE1_VERSION=8.45
ENV PCRE2_VERSION=10.50

RUN apt update
RUN apt install --no-install-recommends -y bzip2 ca-certificates g++ git make python-is-python3 python3 wget

# Build both PCRE1 and PCRE2 from source with static linking
RUN wget -q https://unlimited.dl.sourceforge.net/project/pcre/pcre/${PCRE1_VERSION}/pcre-${PCRE1_VERSION}.tar.bz2 -O pcre-${PCRE1_VERSION}.tar.bz2
RUN tar xjf pcre-${PCRE1_VERSION}.tar.bz2
WORKDIR /pcre-${PCRE1_VERSION}
RUN ./configure \
    CFLAGS="-O3 -DNDEBUG -w -flto=$(nproc) -pipe" \
    --prefix=/usr \
    --disable-shared \
    --enable-static \
    --disable-cpp \
    --disable-pcregrep-libz \
    --disable-pcregrep-libbz2 \
    --disable-pcretest-libreadline
RUN make -j$(nproc) install
WORKDIR /

RUN wget -q https://github.com/PCRE2Project/pcre2/releases/download/pcre2-${PCRE2_VERSION}/pcre2-${PCRE2_VERSION}.tar.bz2 -O pcre2-${PCRE2_VERSION}.tar.bz2
RUN tar xjf pcre2-${PCRE2_VERSION}.tar.bz2
WORKDIR /pcre2-${PCRE2_VERSION}
RUN ./configure \
    CFLAGS="-O3 -DNDEBUG -w -flto=$(nproc) -pipe" \
    --prefix=/usr \
    --disable-shared \
    --enable-static
RUN make -j$(nproc) install
WORKDIR /

# Build cppcheck
RUN git clone --depth 1 --branch "${VERSION}" https://github.com/cppcheck-opensource/cppcheck.git
WORKDIR /cppcheck

ADD patches /patches
RUN if [ -d "../patches/${VERSION}" ]; then git apply --ignore-whitespace ../patches/${VERSION}/*.patch; fi
RUN make \
    CXXFLAGS="-O3 -DNDEBUG -w -flto=$(nproc) -pipe" \
    HAVE_RULES=yes \
    FILESDIR=/usr/share/cppcheck \
    MATCHCOMPILER=yes \
    -j $(nproc) \
    install
RUN strip /usr/bin/cppcheck
RUN mkdir -p /usr/share/cppcheck

# -- Final image

FROM debian:stable-slim

COPY --from=builder /usr/bin/cppcheck /usr/bin/cppcheck
COPY --from=builder /usr/share/cppcheck /usr/share/cppcheck

RUN apt update && \
    apt install -y --no-install-recommends cmake && \
    rm -rf /var/lib/apt/lists/*
