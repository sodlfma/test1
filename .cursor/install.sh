#!/usr/bin/env bash
# Idempotent Cloud Agent install script for this repository.
#
# The repository contains a .NET Core 3.1 console app (prj0730) plus a
# self-contained static HTML app (connection-environments.html). netcoreapp3.1
# is out of support and its runtime cannot be installed on Ubuntu 24.04
# (it depends on libssl1.1 / older ICU). We therefore install the modern .NET
# SDK (LTS 8.0) to build the project, and run the produced 3.1 binary on the
# 8.0 runtime via `DOTNET_ROLL_FORWARD=LatestMajor`.
set -euo pipefail

DOTNET_CHANNEL="8.0"
DOTNET_INSTALL_DIR="${HOME}/.dotnet"
DOTNET_BIN="${DOTNET_INSTALL_DIR}/dotnet"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> Ensuring .NET SDK ${DOTNET_CHANNEL} is installed"
if [ ! -x "${DOTNET_BIN}" ] || ! "${DOTNET_BIN}" --list-sdks 2>/dev/null | grep -q "^${DOTNET_CHANNEL}\."; then
  tmp_script="$(mktemp)"
  curl -fsSL https://dot.net/v1/dotnet-install.sh -o "${tmp_script}"
  bash "${tmp_script}" --channel "${DOTNET_CHANNEL}" --install-dir "${DOTNET_INSTALL_DIR}"
  rm -f "${tmp_script}"
else
  echo "    .NET SDK ${DOTNET_CHANNEL} already present, skipping download."
fi

echo "==> Exposing the dotnet CLI on PATH (/usr/local/bin/dotnet)"
sudo ln -sf "${DOTNET_BIN}" /usr/local/bin/dotnet

echo "==> Writing /etc/profile.d/dotnet.sh (login-shell environment)"
sudo tee /etc/profile.d/dotnet.sh >/dev/null <<EOF
export DOTNET_ROOT="${DOTNET_INSTALL_DIR}"
export PATH="\${PATH}:${DOTNET_INSTALL_DIR}:${DOTNET_INSTALL_DIR}/tools"
# netcoreapp3.1 is EOL; run its output on the installed (newer) runtime.
export DOTNET_ROLL_FORWARD=LatestMajor
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_NOLOGO=1
EOF

# Make the current (non-login) shell match the login-shell environment so the
# rest of this script and the caller can use the CLI immediately.
export DOTNET_ROOT="${DOTNET_INSTALL_DIR}"
export PATH="${PATH}:${DOTNET_INSTALL_DIR}:${DOTNET_INSTALL_DIR}/tools"
export DOTNET_ROLL_FORWARD=LatestMajor
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_NOLOGO=1

echo "==> dotnet version: $(dotnet --version)"

echo "==> Restoring and building prj0730"
dotnet build "${REPO_ROOT}/prj0730/prj0730.csproj" -c Debug

echo "==> Install complete."
