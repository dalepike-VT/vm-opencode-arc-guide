FROM ubuntu:24.04

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      curl \
      ca-certificates \
      git \
      python3 \
    && rm -rf /var/lib/apt/lists/*

# Install OpenCode
RUN curl -fsSL https://opencode.ai/install -o /tmp/install.sh && \
    bash /tmp/install.sh && \
    rm /tmp/install.sh

# Copy VT ARC provider config
RUN mkdir -p /root/.config/opencode
COPY config/opencode.json /root/.config/opencode/opencode.json

# Copy entrypoint (handles API key prompt + connectivity check)
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh && \
    sed -i 's/\r$//' /usr/local/bin/entrypoint.sh

# Working directory for mounted project files
RUN mkdir -p /work
WORKDIR /work

# API key is passed via environment variable at runtime (not baked in)
# Can be set via .env file, -e flag, or entered interactively at launch

ENTRYPOINT ["entrypoint.sh"]
