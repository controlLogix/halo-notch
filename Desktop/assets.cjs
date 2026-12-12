const fs = require("node:fs");
fs.mkdirSync("assets", { recursive: true });
fs.cpSync("../Extensions", "assets/Extensions", { recursive: true });
fs.copyFileSync("../Resources/Brand/Ribbon.png", "assets/Ribbon.png");
fs.copyFileSync("../LICENSE", "assets/LICENSE-Halo");
require("png-to-ico")
  .default("assets/Ribbon.png")
  .then((icon) => fs.writeFileSync("assets/Ribbon.ico", icon));
