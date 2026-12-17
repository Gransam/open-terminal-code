# Image Open Terminal complete, mise a jour automatiquement par GitHub Actions.
ARG GODOT_BASE=common
FROM ghcr.io/open-webui/open-terminal:latest AS common

LABEL org.opencontainers.image.source="https://github.com/Gransam/open-terminal-code" \
      org.opencontainers.image.description="Open Terminal full + common development tools for Open WebUI"

USER root

# Recherche rapide dans le code et les fichiers, et dependances runtime Blender.
RUN apt-get update \
    && apt-get install -y --no-install-recommends ripgrep fd-find shellcheck shfmt git-lfs postgresql-client redis-tools \
      tesseract-ocr tesseract-ocr-eng tesseract-ocr-fra libimage-exiftool-perl \
      libgl1 libegl1 libxi6 libxrender1 libxfixes3 libxkbcommon0 libxrandr2 libxxf86vm1 libsm6 libice6 libgomp1 libwayland-client0 xz-utils mesa-vulkan-drivers vulkan-tools \
    && ln -sf /usr/bin/fdfind /usr/local/bin/fd \
    && rm -rf /var/lib/apt/lists/*

# Tests et automatisation Python.
RUN python -m pip install --no-cache-dir pytest httpx playwright ruff yamllint pytest-cov pytest-asyncio

# Analyse de maillages 3D dans le Python du terminal (bpy est fourni par Blender).
RUN python -m pip install --no-cache-dir trimesh

# Navigateurs Playwright preinstalles dans une couche commune de l'image.
# Les telechargements implicites pendant npm install restent desactives.
ENV PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 \
    PLAYWRIGHT_BROWSERS_PATH=/opt/playwright-browsers \
    PLAYWRIGHT_SKIP_BROWSER_GC=1
# Eviter un prefixe npm force et exposer le vrai diagnostic en cas d'echec.
RUN set -eux; \
    node --version; \
    npm --version; \
    npm install -g --no-audit --no-fund --fetch-retries=3 \
      typescript tsx playwright eslint prettier html-validate \
    || { \
      echo "==== npm install failed: debug logs ===="; \
      find /root/.npm/_logs -type f -name '*debug-0.log' -exec tail -n 90 {} \; || true; \
      exit 1; \
    }; \
    npm cache clean --force; \
    tsc --version; \
    playwright --version

# Installer les revisions officielles Chromium attendues par Playwright Python et Node.
# Inclut le navigateur complet et le headless shell pour launch() sans executablePath.
# Le cache appartient a l'image et reste lisible par l'utilisateur non-root.
RUN set -eux; \
    mkdir -p "$PLAYWRIGHT_BROWSERS_PATH"; \
    python -m playwright --version; \
    playwright --version; \
    env -u PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD python -m playwright install chromium; \
    env -u PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD playwright install chromium; \
    chmod -R a+rX "$PLAYWRIGHT_BROWSERS_PATH"


# Mike Farah yq (Go CLI, not Debian/Python yq).
ARG YQ_VERSION=v4.54.3
RUN set -eux; \
    curl -fL --retry 3 --retry-delay 2 \
      "https://github.com/mikefarah/yq/releases/download/${YQ_VERSION}/yq_linux_amd64" \
      -o /usr/local/bin/yq; \
    chmod +x /usr/local/bin/yq; \
    yq --version

# PowerShell 7 depuis le depot officiel Microsoft pour la version Debian de l'image.
# Cela evite de figer une version et suit les mises a jour lors du build hebdomadaire.
RUN set -eux; \
    . /etc/os-release; \
    curl -fsSLo /tmp/packages-microsoft-prod.deb \
      "https://packages.microsoft.com/config/debian/${VERSION_ID}/packages-microsoft-prod.deb"; \
    dpkg -i /tmp/packages-microsoft-prod.deb; \
    rm -f /tmp/packages-microsoft-prod.deb; \
    apt-get update; \
    apt-get install -y --no-install-recommends powershell; \
    rm -rf /var/lib/apt/lists/*; \
    pwsh -NoLogo -NoProfile -NonInteractive -Command '$PSVersionTable.PSVersion.ToString()'

# Framework de tests PowerShell et analyse statique, disponibles pour chaque workspace.
RUN pwsh -NoLogo -NoProfile -NonInteractive -Command \
    '$ErrorActionPreference = "Stop"; Install-Module -Name Pester,PSScriptAnalyzer -Scope AllUsers -Force -SkipPublisherCheck -ErrorAction Stop; Import-Module Pester -ErrorAction Stop; Import-Module PSScriptAnalyzer -ErrorAction Stop; "PowerShell test modules ready"'

# Capture standardisee avec Chromium systeme, puis test Playwright avec ses navigateurs preinstalles.
COPY scripts/capture-web /usr/local/bin/capture-web
COPY scripts/check-web /usr/local/bin/check-web
COPY scripts/smoke-browser /usr/local/bin/smoke-browser
RUN chmod +x /usr/local/bin/capture-web /usr/local/bin/check-web /usr/local/bin/smoke-browser \
    && python -m py_compile /usr/local/bin/capture-web /usr/local/bin/check-web /usr/local/bin/smoke-browser \
    && test -x /usr/bin/chromium \
    && runuser -u user -- /usr/local/bin/smoke-browser

# WebGPU software validation, independent of host graphics devices.
COPY scripts/smoke-webgpu scripts/check-gpu /usr/local/bin/
RUN chmod +x /usr/local/bin/smoke-webgpu /usr/local/bin/check-gpu \
    && python -m py_compile /usr/local/bin/smoke-webgpu /usr/local/bin/check-gpu \
    && runuser -u user -- /usr/local/bin/smoke-webgpu

# Blender officiel : derniere version stable (toutes branches), ou version precise en option.
# L'archive est verifiee et extraite dans la meme couche, sans conserver le telechargement.
ARG BLENDER_VERSION=latest
COPY scripts/install-blender /tmp/install-blender
RUN python /tmp/install-blender --version "$BLENDER_VERSION" \
    && rm -f /tmp/install-blender

# Test 3D reel : Cycles CPU avec OpenImageDenoise, export GLB et lecture Trimesh.
COPY scripts/smoke-blender /usr/local/bin/smoke-blender
RUN chmod +x /usr/local/bin/smoke-blender \
    && python -m py_compile /usr/local/bin/smoke-blender \
    && blender --version \
    && runuser -u user -- /usr/local/bin/smoke-blender

# Register capabilities only after the corresponding build tests succeed.
COPY scripts/register-capabilities /usr/local/lib/open-terminal/register-capabilities
RUN python -m py_compile /usr/local/lib/open-terminal/register-capabilities \
    && python /usr/local/lib/open-terminal/register-capabilities blender playwright powershell graphics

# Inventaire local, sans installation ni lancement de logiciels lourds.
COPY scripts/list-tools /usr/local/bin/list-tools
COPY scripts/test-list-tools /tmp/test-list-tools
RUN chmod +x /usr/local/bin/list-tools \
    && python -m py_compile /usr/local/bin/list-tools \
    && runuser -u user -- python /tmp/test-list-tools \
    && rm -f /tmp/test-list-tools \
    && runuser -u user -- python -c 'import json, subprocess; d=json.loads(subprocess.check_output(["list-tools", "--all", "--json"], text=True)); assert {"blender", "chromium", "capture-web", "check-web", "smoke-blender", "pwsh", "list-tools"} <= d["commands"].keys(); assert d["blender"]["version"]; assert "trimesh" in d["python_packages"]; assert "playwright" in d["node_global_packages"]; assert {"blender", "playwright", "powershell", "graphics"} <= d["capabilities"].keys(); assert all(f["status"] == "available" for r in d["capabilities"].values() for f in r["capabilities"])'

# Contexte minimal pour tous les modeles IA ; les logiciels restent decouvrables a la demande.
# Garder le prompt systeme dynamique officiel (ne pas definir OPEN_TERMINAL_SYSTEM_PROMPT).
ENV OPEN_TERMINAL_INFO="You have a capable, persistent Linux development environment. Use list-tools to discover installed tools and configured capabilities; use list-tools TOOL for focused details. Reuse installed runtimes, browsers and templates before downloading anything; verify what is missing. Inspect file types before reading, never dump binaries as text, bound command outputs, and implement and test incrementally. Choose freely between integrated Browser tools (when available), Playwright, shell commands, and other methods based on the task. Playwright supports deeper scripted browser automation; neither option is mandatory. Verify results, adapt to failures, and preserve existing work. A headless container can still produce screenshots and renders without a display server: use Chromium/Playwright or Blender CPU rendering. Software WebGPU and WebGL profiles are available without a physical GPU; use list-tools graphics for validated configurations and check-gpu for optional hardware diagnostics. Godot native headless mode does not render; for visual checks of Web exports, capture in a headless browser. For visual tasks, inspect actual pixels with read_file when possible; functional tests alone do not validate appearance. display_file only opens the user viewer."
ENV OPEN_TERMINAL_EXECUTE_DESCRIPTION="Explore the environment and inspect command results. For Open Terminal Browser > Ports live previews, run development servers as managed foreground processes and track them with get_process_status."

# Reprendre l'utilisateur non-root et le repertoire de travail de l'image officielle.
USER user
WORKDIR /home/user

# Production uses the local common stage. The experimental workflow uses the
# already published common image, so both variants can share exact layers.
FROM ${GODOT_BASE} AS final
USER root

# Empty means use the exact production version and checksums from the lock file.
ARG GODOT_VERSION=""
COPY config/godot-production.json /tmp/godot-production.json
COPY scripts/install-godot /tmp/install-godot
RUN python /tmp/install-godot --version "$GODOT_VERSION" --lock /tmp/godot-production.json \
    && rm -f /tmp/install-godot /tmp/godot-production.json

COPY scripts/smoke-godot /usr/local/bin/smoke-godot
RUN chmod +x /usr/local/bin/smoke-godot \
    && python -m py_compile /usr/local/bin/smoke-godot \
    && runuser -u user -- /usr/local/bin/smoke-godot \
    && python /usr/local/lib/open-terminal/register-capabilities godot \
    && runuser -u user -- python -c 'import json, subprocess; d=json.loads(subprocess.check_output(["list-tools", "--json"], text=True)); assert d["godot"]["version"]; assert "godot" in d["groups"]["3D and graphics"]["commands"]; assert {"godot", "blender", "playwright", "powershell", "graphics"} <= d["capabilities"].keys(); assert all(f["status"] == "available" for r in d["capabilities"].values() for f in r["capabilities"])' \
    && runuser -u user -- python -c 'import json, subprocess; d=json.loads(subprocess.check_output(["list-tools", "godot", "--json"], text=True)); assert set(d["capabilities"]) == {"godot"}; assert all(f["status"] == "available" for f in d["capabilities"]["godot"]["capabilities"])' \
    && find /opt/godot/editor_data -mindepth 1 -maxdepth 1 ! -name export_templates -exec rm -rf {} +

USER user
WORKDIR /home/user
