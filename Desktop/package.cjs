const { packager } = require("@electron/packager");
packager({
  dir: __dirname,
  out: "../build/desktop",
  name: "Halo",
  overwrite: true,
  asar: true,
  icon: process.platform === "win32" ? "assets/Ribbon.ico" : undefined,
  ignore:
    /^\/(tests|assets\.cjs|package\.cjs|node_modules|package-lock\.json)(\/|$)/,
  electronVersion: require("./package.json").devDependencies.electron,
}).then(console.log);
