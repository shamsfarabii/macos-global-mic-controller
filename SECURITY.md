# Security Policy

## Supported versions

| Version | Supported |
|---------|-----------|
| 1.0.x   | Yes       |

## Reporting a vulnerability

If you discover a security issue, please **do not** open a public issue.

Instead, report it privately via GitHub Security Advisories on this repository, or contact the maintainer directly through their GitHub profile.

We will acknowledge receipt within 72 hours and aim to provide a fix or mitigation plan as quickly as possible.

## Scope

MicMute is a local menu-bar utility. It does not:

- Connect to the network
- Store or transmit audio
- Require Accessibility permissions
- Run with elevated privileges

Security concerns are most likely to involve local privilege boundaries (TCC/microphone access) or hotkey registration conflicts with other apps.
