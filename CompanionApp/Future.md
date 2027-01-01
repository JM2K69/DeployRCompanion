# Fixes and Features

## Fixes

Nothing planned.

## Features

Validate the guided full-stack setup on a clean Windows Server and use that
validation to replace or refine the bundled POC installer assumptions.

The initial implementation should target the full PXE stack:

1. 2PXE
2. iPXE Web Service
3. StifleR Server
4. StifleR Dashboard
5. DeployR
6. Optional supported agents/components

Design requirements:

- Use SQLite for DeployR by default.
- Do not offer IIS as a setup option.
- Do not install the separate 2PXE iPXE-files archive unless testing on a clean server proves it is required.
- Treat the existing install scripts as POC automation and keep production assumptions explicit.
- Review official packages and verify signatures/identities before installation.
- Detect completed prerequisites and product installs so setup can resume safely.
- Pause at required reboot checkpoints and continue automatically after reboot when possible.
- Keep secrets and license keys out of logs and configuration exports.
