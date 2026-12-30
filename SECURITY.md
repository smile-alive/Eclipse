# Security

Eclipse moves people's real apps and files, so reports about lost data matter as much as reports about security holes. Thank you for taking the time.

## Reporting a problem

Please report it privately through GitHub. Open the repository's **Security** tab and choose **Report a vulnerability**. Don't open a public issue for a security problem.

Tell us what you found, how to reproduce it, your macOS version and the Eclipse commit you tested. Leave out the names of your own hidden items.

If Eclipse has lost track of one of your items, don't delete anything in `~/Library/.eclipse.noindex`. The [README](README.md#faq) explains how to get items back by hand.

## Supported versions

Eclipse has no releases yet. We handle reports against the latest commit on `main`.

## What Eclipse protects

Eclipse keeps hidden items out of sight. It does not encrypt them.

The lock protects the Eclipse window. It does not protect the files, so a person or program that can read your account's files can also read your hidden items. That is how Eclipse is designed, and it isn't a vulnerability. If you need encryption, use FileVault or an encrypted disk image.

Please do report a way to:

- make Eclipse delete, overwrite or lose an item, or move something the user didn't choose
- open the window without Touch ID or the login password
- see the names of hidden items in Eclipse while it is locked
- find a hidden app through Spotlight, the Dock or another app's list while it isn't running, unless the README already lists that case
