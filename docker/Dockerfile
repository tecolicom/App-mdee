#
# Docker image for tecolicom/mdee, run by mdee --docker
#
# At the top of the repository:
#   docker build -f docker/Dockerfile -t tecolicom/mdee:VERSION .
#
# .github/workflows/docker.yml builds it for each tag.
#

# pandoc, and pandoc-plot made for the same version of it, which is not
# distributed for arm64
FROM tecolicom/texlive-pandoc-ja:v1.37 AS pandoc

FROM debian:trixie-slim AS build
RUN apt-get update -qq && apt-get -o Acquire::Retries=5 install -y -qq --no-install-recommends \
    build-essential autoconf automake groff libncurses-dev curl ca-certificates \
    perl cpanminus libcmark-dev

# less 715 or later, for the images in the text: Debian has an older one
ARG LESS_COMMIT=cd66813cd52340332372dcb3c4d79c804762f797
ARG LESS_SHA256=97e0d99a14d7b3730cbdbf4d1e30c972aeceba456520de14c4e4133fceab01c8
RUN curl -fsSL https://github.com/kaz-utashiro/less/archive/$LESS_COMMIT.tar.gz -o /tmp/less.tar.gz \
    && echo "$LESS_SHA256  /tmp/less.tar.gz" | sha256sum -c \
    && mkdir /tmp/less && tar xzf /tmp/less.tar.gz -C /tmp/less --strip-components=1 \
    && cd /tmp/less && make -f Makefile.aut distfiles \
    && sh configure --prefix=/opt/mdee && make && make install

COPY cpanfile /tmp/deps/
RUN cpanm -q --notest --with-recommends -L /opt/mdee --installdeps /tmp/deps
COPY . /tmp/mdee
RUN cpanm -q --notest -L /opt/mdee /tmp/mdee

# The locales which LANG of the host may name, as dozo passes it
RUN apt-get -o Acquire::Retries=5 install -y -qq --no-install-recommends locales \
    && for l in en_US ja_JP; do localedef --no-archive -i $l -f UTF-8 $l.UTF-8 || exit 1; done

# mmdc, for the Mermaid diagrams, which draws by the chromium below
FROM debian:trixie-slim AS node
RUN apt-get update -qq && apt-get -o Acquire::Retries=5 install -y -qq --no-install-recommends \
    nodejs npm ca-certificates
RUN PUPPETEER_SKIP_DOWNLOAD=1 npm install -g --silent --prefix /opt/node @mermaid-js/mermaid-cli@12.2.0
# The sandbox of chromium does not work without the capabilities which
# mdee --docker drops; the container, without network, is in its place
RUN printf '#!/bin/sh\nexec chromium --no-sandbox "$@"\n' > /opt/node/bin/chromium-nosandbox \
    && chmod 755 /opt/node/bin/chromium-nosandbox

# ncurses-term has Ghostty only by the name ghostty, not by that of its TERM
FROM debian:trixie-slim
RUN apt-get update -qq && apt-get -o Acquire::Retries=5 install -y -qq --no-install-recommends \
        perl git ca-certificates python3-venv \
        ncurses-bin libncursesw6 liblua5.4-0 libgmp10 zlib1g libcmark0.30.2 \
        ncurses-term kitty-terminfo \
        chromium fonts-ipaexfont-gothic imagemagick librsvg2-bin nodejs \
    && rm -rf /var/lib/apt/lists/* \
    && ln -s ../g/ghostty /usr/share/terminfo/x/xterm-ghostty
RUN python3 -m venv /opt/py \
    && /opt/py/bin/pip install -q --no-cache-dir \
        setuptools 'pandoc-embedz[all]==1.1.0' \
        matplotlib japanize-matplotlib plotly kaleido
COPY --from=pandoc /usr/local/bin/pandoc /usr/local/bin/pandoc-plot /usr/local/bin/
COPY --from=build /opt/mdee /opt/mdee
COPY --from=build /usr/lib/locale /usr/lib/locale
COPY --from=node /opt/node /opt/node
ENV PATH=/opt/mdee/bin:/opt/py/bin:/opt/node/bin:/usr/local/bin:/usr/bin:/bin \
    PERL5LIB=/opt/mdee/lib/perl5 LANG=C.UTF-8 LESSCHARSET=utf-8 \
    PUPPETEER_EXECUTABLE_PATH=/opt/node/bin/chromium-nosandbox
RUN mdee --version && less --version | head -1 && pandoc-embedz --version && pandoc-plot --version && magick -version && rsvg-convert --version && mmdc --version

# With no command, print the script which installs mdee --bundle:
#   docker run --rm tecolicom/mdee | sh
COPY docker/install.sh /opt/mdee/
RUN sed -i "s/@VERSION@/$(mdee --version)/g" /opt/mdee/install.sh
CMD ["cat", "/opt/mdee/install.sh"]
