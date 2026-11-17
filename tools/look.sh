#!/bin/bash
# Point the Studio edit camera and save a PNG of the Studio window.
#   tools/look.sh <name> <camX> <camY> <camZ> <targetX> <targetY> <targetZ>
S="${SHOT_DIR:-.}"
echo "local c = workspace.CurrentCamera c.CameraType = Enum.CameraType.Fixed c.CFrame = CFrame.lookAt(Vector3.new($2, $3, $4), Vector3.new($5, $6, $7)) c.Focus = CFrame.new($5, $6, $7) print(c.CFrame.Position, c.CFrame.LookVector)" > "$S/_cam.luau"
node "$(dirname "$0")/run-luau.mjs" "$S/_cam.luau" && sleep 2 && powershell -NoProfile -ExecutionPolicy Bypass -File "$(dirname "$0")/shot.ps1" "$S/$1.png" > /dev/null
