# Node LTS, pinned by digest (multi-arch index) so builds are reproducible and a
# retagged image can't slip in. To update, pick the current LTS and run:
#   docker buildx imagetools inspect node:<version>-trixie-slim
# Slim has no compilers; add build-essential below if npm packages need them.
FROM node:26.15.1-trixie-slim@sha256:a74d637856659a6f5bb7e8e815a0c9c0be1901711ae0d0279c1e8a53e8d0c27e

# Tools Claude Code commonly uses. Add your projects' toolchains here
# (python3-venv, golang, etc.); claude-sandbox rebuilds automatically when this file changes.
RUN apt-get update && apt-get install -y --no-install-recommends \
      git ripgrep jq curl less procps python3 ca-certificates \
    && rm -rf /var/lib/apt/lists/*

ARG CLAUDE_CODE_VERSION=latest
RUN npm install -g @anthropic-ai/claude-code@${CLAUDE_CODE_VERSION} \
    && npm cache clean --force

# Pre-create the config folder so the named volume is owned by `node`.
RUN mkdir -p /home/node/.claude && chown node:node /home/node/.claude

# Keep all Claude Code state on the volume; update via `claude-sandbox rebuild`
# (the in-container auto-updater can't write to the global npm folder).
ENV CLAUDE_CONFIG_DIR=/home/node/.claude \
    DISABLE_AUTOUPDATER=1

USER node

# Project files are owned by your Mac user, not `node`; let git work on them.
RUN git config --global --add safe.directory '*'
