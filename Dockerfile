FROM python:3.11-slim-bookworm AS builder

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_ROOT_USER_ACTION=ignore

WORKDIR /build
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        build-essential \
        libjpeg62-turbo-dev \
        zlib1g-dev \
        libwebp-dev \
        libpng-dev \
        libtiff-dev \
        libopenjp2-7-dev \
        libfreetype6-dev \
        libffi-dev \
        libssl-dev \
        liblmdb-dev \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN python -m venv /opt/venv

ENV PATH="/opt/venv/bin:$PATH"

COPY requirements.txt .

RUN python -m pip install --upgrade pip setuptools wheel && \
    pip install --prefer-binary -r requirements.txt && \
    pip check

    
FROM python:3.11-slim-bookworm AS runtime

WORKDIR /app

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONOPTIMIZE=1 \
    PYTHONUTF8=1 \
    PYTHONHASHSEED=random \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1 \
    PATH="/opt/venv/bin:$PATH" \
    DATA_DIR=/app/data \
    TZ=MSK-3

ENV OPENBLAS_NUM_THREADS=1 \
    OMP_NUM_THREADS=1 \
    MKL_NUM_THREADS=1 \
    NUMEXPR_NUM_THREADS=1 \
    BLIS_NUM_THREADS=1

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        libjpeg62-turbo \
        zlib1g \
        libwebp7 \
        libwebpdemux2 \
        libwebpmux3 \
        libpng16-16 \
        libtiff6 \
        libopenjp2-7 \
        libfreetype6 \
        libffi8 \
        libssl3 \
        liblmdb0 \
        libjemalloc2 \
        libgomp1 \
        fonts-dejavu-core \
        tini \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    && ln -s "$(find /usr/lib -name libjemalloc.so.2 -print -quit)" \
        /usr/local/lib/libjemalloc.so.2

ENV LD_PRELOAD=/usr/local/lib/libjemalloc.so.2 \
    MALLOC_CONF="background_thread:true,dirty_decay_ms:1000,muzzy_decay_ms:1000,narenas:2,metadata_thp:disabled"

COPY --from=builder /opt/venv /opt/venv

RUN groupadd --system --gid 10001 bot && \
    useradd --system \
        --uid 10001 \
        --gid bot \
        --home-dir /app \
        --shell /usr/sbin/nologin \
        bot

COPY . .

RUN mkdir -p /app/data /app/cache && \
    chown -R bot:bot /app/data /app/cache

ENV HOME=/app \
    XDG_CACHE_HOME=/app/cache

USER bot

EXPOSE 8000

STOPSIGNAL SIGTERM

ENTRYPOINT ["/usr/bin/tini", "--"]

CMD ["python", "main.py"]
