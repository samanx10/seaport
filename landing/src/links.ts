const RELEASE = "https://github.com/samanx10/seaport/releases/latest/download";

export const links = {
  mac: `${RELEASE}/SeaPort.dmg`,
  windows: `${RELEASE}/SeaPort-Windows-x64.exe`,
  npm: "https://www.npmjs.com/package/seaport-cli",
  github: "https://github.com/samanx10/seaport",
  issues: "https://github.com/samanx10/seaport/issues",
  license: "https://github.com/samanx10/seaport/blob/main/LICENSE",
  blog: "/blog/",
} as const;

export const commands = {
  npm: "npm i -g seaport-cli",
  brew: "brew trust samanx10/tap && brew install --cask samanx10/tap/seaport",
} as const;
