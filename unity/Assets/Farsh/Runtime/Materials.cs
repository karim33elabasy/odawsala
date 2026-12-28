using System.Collections.Generic;
using UnityEngine;

namespace Farsh
{
    /// <summary>Shared materials, one per colour and finish.</summary>
    public static class Materials
    {
        static readonly Dictionary<(string, string), Material> Cache = new Dictionary<(string, string), Material>();
        static readonly int Smoothness = Shader.PropertyToID("_Smoothness");
        static readonly int Metallic = Shader.PropertyToID("_Metallic");
        static readonly int BaseColor = Shader.PropertyToID("_BaseColor");
        static readonly int Emission = Shader.PropertyToID("_EmissionColor");

        public static Material Get(string color, string finish)
        {
            if (Cache.TryGetValue((color, finish), out var known)) return known;
            var material = New(finish == "glass");
            SetColor(material, color);
            var (smooth, metal) = finish switch
            {
                "metal" => (0.7f, 0.8f),
                "gold" => (0.65f, 0.7f),
                "glass" => (0.9f, 0f),
                "white" => (0.55f, 0f),
                "dark" => (0.6f, 0f),
                "wood" or "darkWood" => (0.35f, 0f),
                _ => (0.18f, 0f),
            };
            material.SetFloat(Smoothness, smooth);
            material.SetFloat(Metallic, metal);
            if (finish == "lamp") material.SetColor(Emission, material.GetColor(BaseColor) * 1.4f);
            return Cache[(color, finish)] = material;
        }

        /// <summary>A material the caller owns, for surfaces that get recoloured.</summary>
        public static Material New(bool glass = false)
        {
            // Loaded from Resources so the build keeps the shader variants.
            var material = new Material(Resources.Load<Material>(glass ? "FarshGlass" : "FarshLit"));
            material.SetColor(Emission, Color.black);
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
