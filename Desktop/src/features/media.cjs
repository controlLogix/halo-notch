const { execFile } = require("node:child_process");
const { promisify } = require("node:util");
const { childEnvironment } = require("./clients.cjs");
const run = promisify(execFile);
const commands = {
  status: "",
  previous: "TrySkipPreviousAsync",
  toggle: "TryTogglePlayPauseAsync",
  next: "TrySkipNextAsync",
};
async function media(source, action) {
  if (
    !Object.hasOwn(commands, action) ||
    !["System", "Spotify"].includes(source)
  )
    throw Error("Choose a media control.");
  const opts = {
    timeout: 8000,
    windowsHide: true,
    maxBuffer: 64000,
    env: childEnvironment(),
  };
  if (process.platform === "linux") {
    const args = source === "Spotify" ? ["--player=spotify"] : [];
    if (action !== "status")
      await run(
        "playerctl",
        [...args, action === "toggle" ? "play-pause" : action],
        opts,
      );
    const { stdout } = await run(
      "playerctl",
      [...args, "metadata", "--format", "{{title}}\n{{artist}}\n{{status}}"],
      opts,
    );
    const [title, artist, status] = stdout.trim().split("\n");
    return { title, artist, playing: status === "Playing" };
  }
  if (process.platform !== "win32")
    return { title: "System media", artist: "Use native Halo on macOS" };
  // Bridge the Windows session API from Windows PowerShell. Only constants enter the command.
  const script = `
 [Console]::OutputEncoding = [Text.Encoding]::UTF8
 $ErrorActionPreference='Stop'
 Add-Type -AssemblyName System.Runtime.WindowsRuntime
 $async=[System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 -and $_.GetGenericArguments().Count -eq 1 } | Select-Object -First 1
 function Wait-HaloOperation($op,[Type]$type) {
   $task=$async.MakeGenericMethod($type).Invoke($null,@($op))
   if (!$task.Wait(3000)) { throw 'Media timeout' }
   $task.Result
 }
 $type=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType=WindowsRuntime]
 $manager=Wait-HaloOperation ($type::RequestAsync()) $type
 $player=${source === "Spotify" ? "$manager.GetSessions() | Where-Object { $_.SourceAppUserModelId -match 'Spotify' } | Select-Object -First 1" : "$manager.GetCurrentSession()"}
 if (!$player) { throw 'No session' }
 ${action === "status" ? "" : "$null=Wait-HaloOperation ($player." + commands[action] + "()) ([bool])"}
 $m=Wait-HaloOperation ($player.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties, Windows.Media.Control, ContentType=WindowsRuntime])
 @{title=$m.Title;artist=$m.Artist;playing=($player.GetPlaybackInfo().PlaybackStatus.ToString() -eq 'Playing')} | ConvertTo-Json -Compress
 `;
  const { stdout } = await run(
    "powershell.exe",
    ["-NoProfile", "-NonInteractive", "-Command", script],
    opts,
  );
  return JSON.parse(stdout.trim());
}
module.exports = { media };
