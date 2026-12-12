# Build on Halo

Halo is MIT licensed. Extensions, fixes, alternative layouts and forks are welcome. Please report sensitive issues [privately](SECURITY.md).

## Pick a starting point

| Goal | Start here |
| --- | --- |
| Create a new command | Copy [Meeting note](examples/meeting-note.json), give it a unique ID and read the [manifest reference](docs/extensions.md). |
| Connect another app | Use the [loopback API](docs/api.md) and keep tokens outside the repo. |
| Change the panel | Open the [design system](docs/design/README.md). Update the relevant tokens, preview, screenshot and change record. |
| Add an AI provider | Extend Mac Ask and Desktop clients. Cover image routing, cancel, missing credentials and errors with fixtures. Never silently retry against another provider. |

## Local checks

On macOS use Xcode 26+ and run `swift test` followed by `scripts/bundle.sh --universal`. Launch `build/Halo.app/Contents/MacOS/Halo --demo --open --tab ask` for screenshots. Use only sample data. Use `--design` to inspect components. The synthetic capture test is opt-in with `HALO_TEST_WINDOW=1` on a Mac with screen capture permission.

For Windows and Linux use Node 24. In Desktop, run `npm ci --ignore-scripts`, `npm test`, then `npm run package`. Launch the packaged binary with `--smoke` to check the five tabs and bundled integrations. Run `npm start` for an interactive session.

From the repository root, run `git diff --check` and `node .bytedesk/design-patterns/check.mjs check --root .`. The [review instructions](.bytedesk/design-patterns/README.md) describe how to update evidence and the source digest after inspecting a change. Explain the reason for a change, list the platforms tested and identify anything still unverified. Do not include private profile data, secrets or real clipboard screenshots.

## Releases

The app plist and desktop package versions must match. The maintainers tag a reviewed commit with v followed by that version. CI builds all three archives, launches them, checks the packaged files and publishes SHA256SUMS with the release. Manual and pull request builds do not publish.
