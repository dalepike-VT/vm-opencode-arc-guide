FROM ubuntu:24.04
ARG OPENCODE_VERSION=1.2.6

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      curl \
      ca-certificates \
      git \
      python3 \
    && rm -rf /var/lib/apt/lists/*

# Create an unprivileged runtime user
RUN useradd --create-home --shell /bin/bash opencode

# Install OpenCode
RUN curl -fsSL https://opencode.ai/install -o /tmp/install.sh && \
    chmod +x /tmp/install.sh && \
    su - opencode -c "VERSION=${OPENCODE_VERSION} bash /tmp/install.sh" && \
    rm /tmp/install.sh && \
    ln -sf /home/opencode/.opencode/bin/opencode /usr/local/bin/opencode

# Copy VT ARC provider config
COPY config/opencode.json /tmp/opencode.json
RUN mkdir -p /home/opencode/.config/opencode && \
    cp /tmp/opencode.json /home/opencode/.config/opencode/opencode.json && \
    chown -R opencode:opencode /home/opencode/.config && \
    rm /tmp/opencode.json

# Copy entrypoint (handles API key prompt + connectivity check)
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh && \
    sed -i 's/\r$//' /usr/local/bin/entrypoint.sh && \
    head -1 /usr/local/bin/entrypoint.sh | grep -q '#!/bin/bash' || \
      (echo "ERROR: entrypoint.sh has invalid shebang (possible Windows line endings)" && exit 1)

# Working directory for mounted project files
RUN mkdir -p /work && \
    chown opencode:opencode /work
WORKDIR /work

# API key is passed via environment variable at runtime (not baked in)
# Can be set via .env file, -e flag, or entered interactively at launch

USER opencode

ENTRYPOINT ["entrypoint.sh"]
