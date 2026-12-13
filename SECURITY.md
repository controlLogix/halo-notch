# Security policy

Please use [Report a vulnerability](https://github.com/controlLogix/halo-notch/security/advisories/new) for sensitive reports. Include the Halo version, operating system, affected feature and a minimal example with invented data. Do not post tokens, private screenshots, prompts, profile folders or live webhook URLs. We maintain the latest release.

## Trust boundaries

- Halo is a local desktop app. The Mac app can access items you authorize through Accessibility, camera and screen capture permissions. Use the narrowest capture you need. A window can show more than the selected passage.
- **Local CLI** means Halo starts the client on your machine. The client has its own account, permissions, network access and retention rules. It may send prompts to a cloud service. The API route uses the provider you choose. Only the supported Apple Intelligence route performs model inference on-device in Halo.
- Provider API credentials belong in Settings. macOS uses Keychain. Windows and Linux use OS-backed Electron safeStorage. An unlocked user session, other software running as you, a trusted extension or a compromised device can still access information.
- Clipboard history, file references, local settings and saved captures are local user data. Treat them as sensitive. Password markers are best effort. Pause history before handling credentials. Do not use a synced folder for secrets.
- Inspect every extension before enabling it. Shell actions run with your account privileges. HTTP actions can transmit data. Widgets can run without another click. Run only software and manifests you trust.
- The local API accepts loopback requests. Treat the bearer token like a password. Disable the API when unused. To replace a compromised token, quit Halo, remove the api-token file in its data directory, then reopen Halo and update authorized integrations.
- If a provider credential was ever shared, revoke or rotate it with the provider. Removing a file or a commit does not revoke a key. See [GitHub’s remediation guidance](https://docs.github.com/en/code-security/secret-scanning/working-with-secret-scanning-and-push-protection/remediating-a-leaked-secret).

## Distribution

Download archives from [Halo releases](https://github.com/controlLogix/halo-notch/releases). Compare SHA-256 with SHA256SUMS from that release. Checksums detect differences from the published archives. The Mac app is ad-hoc signed and lacks notarization. Windows and Linux packages are unsigned. See the [review scope and residual risks](docs/security-review.md).

## Today integrations

Calendar connections are optional. macOS uses accounts already added to Calendar. On Windows and Linux, use only an OAuth client registration you control or that your employer approved. Tokens are encrypted locally, while calendar labels, client IDs, notes, tasks and preferences are ordinary local profile data. Calendar titles and meeting links are excluded from the loopback API. Meeting links still come from invitations, so verify the sender. See [Today setup](docs/today.md) for disconnection and provider revocation.

Media controls act on an installed player. Enabling Spotify artwork lets Halo request cover images from Spotify. Local timed text stays in memory. The agent hook publishes status and a hashed identifier, without prompts or tool arguments. A notification never grants approval.
