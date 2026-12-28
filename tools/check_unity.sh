#!/usr/bin/env bash
# Compiles the Unity scripts and runs the mesh tests with the compiler inside a
# Unity install. Needs no licence, so it works in CI and cloud sessions. It does
# not replace opening the project: nothing is imported or rendered.
#
# Usage: UNITY_DATA=/path/to/Editor/Data EMBED=/path/to/Assets/FlutterEmbed tools/check_unity.sh
set -euo pipefail
: "${UNITY_DATA:?set to the Data folder of Unity 6000.3}" "${EMBED:?set to the FlutterEmbed scripts folder}"
src="$(cd "$(dirname "$0")/../unity/Assets/OdaWSala" && pwd)"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

engine=("$UNITY_DATA"/Managed/UnityEngine/*.dll)
std=("$UNITY_DATA"/NetStandard/ref/2.1.0/*.dll "$UNITY_DATA"/NetStandard/compat/2.1.0/shims/netfx/*.dll)
nunit="$(find "$UNITY_DATA" -path '*ext.nunit*' -name nunit.framework.dll | head -1)"

compile() { # name, "references", sources...
  local name=$1 refs=$2; shift 2
  "$UNITY_DATA/NetCoreRuntime/dotnet" "$UNITY_DATA/DotNetSdkRoslyn/csc.dll" -nologo -noconfig -nostdlib \
    -langversion:9.0 -warnaserror+ -nowarn:1701,1702,CS0618 -target:library -out:"$out/$name.dll" \
    ${defines:+-define:$defines} $(for r in "${std[@]}"; do echo "-r:$r"; done) $refs "$@"
  echo "compiled $name"
}
engine_refs="$(printf -- '-r:%s ' "${engine[@]}")"

for defines in "UNITY_6000_0_OR_NEWER;UNITY_6000;UNITY_ANDROID" "UNITY_6000_0_OR_NEWER;UNITY_6000;UNITY_IOS"; do
  echo "== ${defines##*;}"
  compile OdaWSala.Core "" "$src"/Core/*.cs
  compile FlutterEmbed.Runtime "$engine_refs" "$EMBED"/SendToFlutter/*.cs
  compile OdaWSala.Runtime "$engine_refs -r:$out/OdaWSala.Core.dll -r:$out/FlutterEmbed.Runtime.dll" "$src"/Runtime/*.cs
done

echo "== editor"
defines="UNITY_EDITOR;UNITY_6000_0_OR_NEWER;UNITY_6000;UNITY_ANDROID"
# The exporter's iOS half needs Xcode modules; a stub keeps this check portable.
echo 'public class ProjectExporterBatchmode { public static void ExportProject() {} }' > "$out/stub.cs"
compile FlutterEmbed.Editor "" "$out/stub.cs"
compile OdaWSala.Editor "$engine_refs -r:$out/FlutterEmbed.Editor.dll" "$src"/Editor/*.cs

echo "== tests"
cat > "$out/run.cs" <<'CS'
public static class Run { public static int Main() {
  int bad = 0;
  foreach (var t in typeof(Run).Assembly.GetTypes())
    foreach (var m in t.GetMethods())
      if (m.IsDefined(typeof(NUnit.Framework.TestAttribute), false))
        try { m.Invoke(System.Activator.CreateInstance(t), null); System.Console.WriteLine("ok   " + m.Name); }
        catch (System.Reflection.TargetInvocationException e) { bad++; System.Console.WriteLine("FAIL " + m.Name + "\n" + e.InnerException.Message); }
  return bad; } }
CS
mono="$UNITY_DATA/MonoBleedingEdge"
cp "$nunit" "$out/"
"$UNITY_DATA/NetCoreRuntime/dotnet" "$UNITY_DATA/DotNetSdkRoslyn/csc.dll" -nologo -noconfig -nostdlib -langversion:9.0 \
  -r:"$mono/lib/mono/4.7.1-api/mscorlib.dll" -r:"$mono/lib/mono/4.7.1-api/System.dll" -r:"$mono/lib/mono/4.7.1-api/System.Core.dll" \
  -r:"$mono/lib/mono/4.7.1-api/Facades/netstandard.dll" -r:"$nunit" -out:"$out/tests.exe" \
  "$src"/Core/*.cs "$src"/Tests/*.cs "$out/run.cs"
"$mono/bin/mono" "$out/tests.exe"
