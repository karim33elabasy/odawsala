using System.IO;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;

namespace OdaWSala.EditorTools
{
    /// <summary>
    /// Prepares the project and exports it into the Flutter app. Used by
    /// tools/export_unity.sh. By hand: run OdaWSala > Prepare project, then
    /// Flutter Embed > Export project to Flutter app.
    /// </summary>
    public static class FlatBuild
    {
        const string ScenePath = "Assets/OdaWSala/Main.unity";
        const string ResourcesPath = "Assets/OdaWSala/Resources";

        /// <summary>Entry point for batch mode; needs -buildTarget and -exportPath.</summary>
        public static void Export()
        {
            Prepare();
            ProjectExporterBatchmode.ExportProject();
        }

        [MenuItem("OdaWSala/Prepare project")]
        public static void Prepare()
        {
            CreateMaterials();
            CreateScene();

            foreach (var target in new[] { NamedBuildTarget.Android, NamedBuildTarget.iOS })
            {
                PlayerSettings.SetScriptingBackend(target, ScriptingImplementation.IL2CPP);
                PlayerSettings.SetApplicationIdentifier(target, "com.odawsala.app");
            }
            PlayerSettings.colorSpace = ColorSpace.Linear;
            // The exporter insists on both; the app's build.gradle.kts packs arm64 only.
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARMv7 | AndroidArchitecture.ARM64;
            PlayerSettings.Android.applicationEntry = AndroidApplicationEntry.Activity;
            PlayerSettings.iOS.targetDevice = iOSTargetDevice.iPhoneAndiPad;
            PlayerSettings.iOS.targetOSVersionString = "15.0";
            EditorUserBuildSettings.exportAsGoogleAndroidProject = true;
            AssetDatabase.SaveAssets();
        }

        static void CreateScene()
        {
            // Everything is created at run time by FlatBridge, so the scene is empty.
            if (!File.Exists(ScenePath))
            {
                var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
                EditorSceneManager.SaveScene(scene, ScenePath);
            }
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) };
        }

        static void CreateMaterials()
        {
            Directory.CreateDirectory(ResourcesPath);
            AssetDatabase.Refresh();
            var shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null) throw new BuildFailedException("URP Lit shader not found; is URP installed?");

            Save("FlatLit", () => Matte(Relief(new Material(shader))));
            Save("FlatMetal", () => Relief(new Material(shader)));
            Save("FlatGlass", () =>
            {
                var m = Matte(new Material(shader));
                m.SetFloat("_Surface", 1);
                m.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
                m.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
                m.SetFloat("_ZWrite", 0);
                m.SetOverrideTag("RenderType", "Transparent");
                m.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
                m.renderQueue = (int)RenderQueue.Transparent;
                m.SetColor("_BaseColor", new Color(1, 1, 1, 0.35f));
                return m;
            });
        }

        static Material Relief(Material m)
        {
            m.EnableKeyword("_EMISSION");
            m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
            m.SetColor("_EmissionColor", Color.black);
            // Keeps the shader variant with relief in the build.
            m.EnableKeyword("_NORMALMAP");
            m.SetTexture("_BumpMap", FlatNormal());
            return m;
        }

        /// <summary>No highlights and no reflected surroundings.</summary>
        static Material Matte(Material m)
        {
            m.SetFloat("_SpecularHighlights", 0);
            m.SetFloat("_EnvironmentReflections", 0);
            m.EnableKeyword("_SPECULARHIGHLIGHTS_OFF");
            m.EnableKeyword("_ENVIRONMENTREFLECTIONS_OFF");
            return m;
        }

        static Texture2D FlatNormal()
        {
            const string path = ResourcesPath + "/FlatNormal.asset";
            var known = AssetDatabase.LoadAssetAtPath<Texture2D>(path);
            if (known != null) return known;
            var texture = new Texture2D(4, 4, TextureFormat.RGBA32, false, true);
            var pixels = new Color32[16];
            for (int i = 0; i < pixels.Length; i++) pixels[i] = new Color32(128, 128, 255, 255);
            texture.SetPixels32(pixels);
            texture.Apply();
            AssetDatabase.CreateAsset(texture, path);
            return texture;
        }

        static void Save(string name, System.Func<Material> create)
        {
            string path = $"{ResourcesPath}/{name}.mat";
            // Always made afresh, so changes here reach projects prepared earlier.
            AssetDatabase.DeleteAsset(path);
            AssetDatabase.CreateAsset(create(), path);
        }
    }
}
