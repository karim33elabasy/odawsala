using System.Collections.Generic;
using UnityEngine;

namespace OdaWSala
{
    /// <summary>Shared materials, one per colour and finish.</summary>
    public static class Materials
    {
        static readonly Dictionary<(string, string), Material> Cache = new Dictionary<(string, string), Material>();
        static readonly int Smoothness = Shader.PropertyToID("_Smoothness");
        static readonly int Metallic = Shader.PropertyToID("_Metallic");
        static readonly int BaseColor = Shader.PropertyToID("_BaseColor");
        static readonly int BaseMap = Shader.PropertyToID("_BaseMap");
        static readonly int BumpMap = Shader.PropertyToID("_BumpMap");
        static readonly int BumpScale = Shader.PropertyToID("_BumpScale");
        static readonly Dictionary<string, (Texture2D shade, Texture2D normal)> Patterns =
            new Dictionary<string, (Texture2D, Texture2D)>();
        static readonly int Emission = Shader.PropertyToID("_EmissionColor");

        public static Material Get(string color, string finish)
        {
            if (Cache.TryGetValue((color, finish), out var known)) return known;
            var material = New(finish == "glass" || finish == "sheer");
            SetColor(material, color);
            var (smooth, metal) = finish switch
            {
                "metal" => (0.7f, 0.8f),
                "gold" => (0.65f, 0.7f),
                "glass" => (0.9f, 0f),
                "mirror" => (0.95f, 0.95f),
                "white" => (0.55f, 0f),
                "stone" => (0.6f, 0f),
                "tile" or "smallTile" => (0.62f, 0f),
                "marble" or "marbleTile" => (0.78f, 0f),
                "steel" => (0.55f, 0.75f),
                "screen" => (0.88f, 0f),
                "leather" => (0.42f, 0f),
                "velvet" => (0.28f, 0f),
                "planks" or "herringbone" => (0.45f, 0f),
                "terrazzo" or "checker" => (0.6f, 0f),
                "cement" => (0.35f, 0f),
                "concrete" => (0.25f, 0f),
                "fabric" or "soft" or "sheer" or "carpet" => (0.05f, 0f),
                "main" => (0.4f, 0f),
                "dark" => (0.6f, 0f),
                "wood" or "darkWood" or "grain" => (0.38f, 0f),
                _ => (0.18f, 0f),
            };
            material.SetFloat(Smoothness, smooth);
            material.SetFloat(Metallic, metal);
            Texture(material, finish);
            if (finish == "sheer") SetAlpha(material, 0.55f);
            if (finish == "lamp") material.SetColor(Emission, material.GetColor(BaseColor) * 1.4f);
            return Cache[(color, finish)] = material;
        }

        static void Texture(Material material, string finish)
        {
            // Pattern, size of one repeat in metres, strength of the relief.
            var (name, metres, relief) = finish switch
            {
                "wood" or "darkWood" or "grain" => ("wood", 0.7f, 0.5f),
                "fabric" or "soft" => ("fabric", 0.11f, 0.7f),
                "tile" => ("tile", 1.2f, 0.6f),
                "smallTile" => ("tile", 0.6f, 0.6f),
                "velvet" => ("fabric", 0.05f, 0.25f),
                "carpet" => ("fabric", 0.32f, 1f),
                "leather" => ("leather", 0.25f, 0.5f),
                "marble" => ("marble", 1.4f, 0f),
                "steel" => ("brushed", 0.5f, 0.15f),
                "marbleTile" => ("marbleTile", 1.2f, 0.4f),
                "planks" => ("planks", 1.2f, 0.6f),
                "herringbone" => ("herringbone", 0.8f, 0.6f),
                "terrazzo" => ("terrazzo", 0.8f, 0.2f),
                "checker" => ("checker", 0.6f, 0.5f),
                "cement" => ("cement", 0.4f, 0.4f),
                "concrete" => ("concrete", 2.5f, 0.15f),
                _ => (null, 1f, 0f),
            };
            if (name == null) return;
            if (!Patterns.TryGetValue(name, out var maps))
            {
                var pattern = name switch
                {
                    "wood" => SurfacePattern.Wood(),
                    "fabric" => SurfacePattern.Fabric(),
                    "leather" => SurfacePattern.Leather(),
                    "marble" => SurfacePattern.Marble(),
                    "brushed" => SurfacePattern.Brushed(),
                    "marbleTile" => SurfacePattern.MarbleTile(),
                    "planks" => SurfacePattern.Planks(),
                    "herringbone" => SurfacePattern.Herringbone(),
                    "terrazzo" => SurfacePattern.Terrazzo(),
                    "checker" => SurfacePattern.Checker(),
                    "cement" => SurfacePattern.Cement(),
                    "concrete" => SurfacePattern.Concrete(),
                    _ => SurfacePattern.Tile(),
                };
                Patterns[name] = maps = (Load(pattern.Size, pattern.Shade, false), Load(pattern.Size, pattern.Normal, true));
            }
            var scale = Vector2.one / metres;
            material.SetTexture(BaseMap, maps.shade);
            material.SetTextureScale(BaseMap, scale); // The relief follows the base map's scale.
            material.SetTexture(BumpMap, maps.normal);
            material.SetFloat(BumpScale, relief);
        }

        static Texture2D Load(int size, byte[] rgba, bool linear)
        {
            var texture = new Texture2D(size, size, TextureFormat.RGBA32, true, linear) { anisoLevel = 4 };
            texture.SetPixelData(rgba, 0);
            texture.Apply(true, true);
            return texture;
        }

        static void SetAlpha(Material material, float alpha)
        {
            var c = material.GetColor(BaseColor);
            c.a = alpha;
            material.SetColor(BaseColor, c);
        }

        /// <summary>A soft room-like surrounding, so gold and chrome have something to reflect.</summary>
        public static Cubemap Surroundings()
        {
            const int size = 32;
            var cube = new Cubemap(size, TextureFormat.RGBA32, true);
            var colors = new Color[size * size];
            foreach (var face in new[] { CubemapFace.PositiveX, CubemapFace.NegativeX, CubemapFace.PositiveY,
                         CubemapFace.NegativeY, CubemapFace.PositiveZ, CubemapFace.NegativeZ })
            {
                for (int y = 0; y < size; y++)
                for (int x = 0; x < size; x++)
                {
                    float u = 2 * (x + 0.5f) / size - 1, v = 1 - 2 * (y + 0.5f) / size;
                    float up = face == CubemapFace.PositiveY ? 1 : face == CubemapFace.NegativeY ? -1 : v;
                    up /= Mathf.Sqrt(1 + u * u + v * v);
                    var c = up > 0
                        ? Color.Lerp(new Color(0.72f, 0.69f, 0.64f), new Color(0.95f, 0.96f, 0.97f), up)
                        : Color.Lerp(new Color(0.72f, 0.69f, 0.64f), new Color(0.36f, 0.31f, 0.27f), -up * 1.5f);
                    // A bright window on two opposite sides.
                    bool side = face == CubemapFace.PositiveX || face == CubemapFace.NegativeX;
                    if (side && Mathf.Abs(u) < 0.45f && v > -0.1f && v < 0.65f) c = Color.white;
                    colors[y * size + x] = c;
                }
                cube.SetPixels(colors, face);
            }
            cube.Apply(true, true);
            return cube;
        }

        /// <summary>A material the caller owns, for surfaces that get recoloured.</summary>
        public static Material New(bool glass = false)
        {
            // Loaded from Resources so the build keeps the shader variants.
            var material = new Material(Resources.Load<Material>(glass ? "FlatGlass" : "FlatLit"));
            material.SetColor(Emission, Color.black);
            material.SetFloat(Smoothness, 0.12f);
            return material;
        }

        public static void SetColor(Material material, string hex)
        {
            if (!ColorUtility.TryParseHtmlString(hex, out var c)) c = Color.magenta;
            c.a = material.GetColor(BaseColor).a;
            material.SetColor(BaseColor, c);
        }
    }
}
