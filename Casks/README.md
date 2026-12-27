# Homebrew cask

Users install SeaPort with:

```sh
brew trust samanx10/tap
brew install --cask samanx10/tap/seaport
```

`seaport.rb` here is a template. On every release, the
[release workflow](../.github/workflows/release.yml) fills in the version and
SHA-256 and pushes the cask to
[samanx10/homebrew-tap](https://github.com/samanx10/homebrew-tap) using the
`TAP_DEPLOY_KEY` secret (a write deploy key on the tap). Users get the update
with `brew upgrade --cask seaport`.

Edit this template, not the tap, when the cask needs to change. Builds aren't
notarized yet, so the cask clears the quarantine flag after install; drop that
`postflight` once releases are signed with a Developer ID.
