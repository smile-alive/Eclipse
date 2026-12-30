# Contributing to Eclipse

Thanks for helping. Bug fixes and translations are welcome.

Eclipse does one job. You add things, open them and take them out again. Please open an issue before you work on a new feature, because it may not fit.

## Set up

Install the tools listed in the [README](README.md#install). `make run` also needs `APP_TEAM_ID`, which the same section explains. Then run:

```bash
make hooks   # run make lint before every commit
make check   # lint, test and build
make run     # quit the running Eclipse and open the Debug build
```

`Eclipse.xcodeproj` is generated, so change `project.yml` instead. Run `make help` to see the other commands.

The Debug and Release builds share the same hidden items. If you use Eclipse yourself, `make run` works on your real files.

## Never lose a user's data

This rule comes before everything else.

- Move items only with `Rename.move`. It renames within one disk and fails if the target exists. `FileManager.moveItem` can copy and then delete, so don't use it.
- Never delete or overwrite an item, and never touch an app's data folders.
- Write `record.plist` to disk before you move an item, so that Eclipse can recover from a crash or a power cut at any step.
- If you change how items move, add a test that stops halfway.

Don't try out code on `~/Library/.eclipse.noindex`. The unit tests use temporary folders and a fake Dock, and new tests should do the same.

## Where the code is

`Packages/EclipseCore` holds the rules and has unit tests. `macOS` holds the interface and has none, so put logic in `EclipseCore` when you can.

[AGENTS.md](AGENTS.md) goes further. It lists which file to change for what, the traps we have run into, and the conventions for code, interface and wording. It is in Chinese, and so are the code comments. You can write your comments and pull request in English.

## Pull requests

- Run `make check` and fix every warning.
- Keep a pull request to one change, and say how you tested it.
- Add a test for new logic.
- For a change to the interface, include screenshots in light and dark mode. Use made-up files.
- Write interface text in English, and add the Simplified Chinese translation to `Shared/Localizable.xcstrings` by hand. If you don't know Chinese, say so in the pull request.
- If you change what Eclipse does, update `docs/prd.md`, `README.md` and `README.zh-CN.md`. If you don't know Chinese, describe the change in the pull request instead.
- Use [Conventional Commits](https://www.conventionalcommits.org/) for commit messages, for example `fix(core): keep the original name when a file is restored`.

## Reporting a bug

Open an issue with your macOS version, what you did and what happened. Leave out the names of your own hidden items. For a security problem, follow [SECURITY.md](SECURITY.md) instead.

## Code of conduct

Be respectful and assume good intent. Harassment of any kind isn't tolerated.
