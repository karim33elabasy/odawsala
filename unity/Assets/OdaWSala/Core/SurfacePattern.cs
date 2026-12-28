using System;

namespace OdaWSala
{
    /// <summary>
    /// Seamless surface patterns computed at start-up, so the app ships no image
    /// files. Free of UnityEngine for the same reason as PrimitiveMesh.
    /// </summary>
    public sealed class SurfacePattern
    {
        public readonly int Size;

        /// <summary>RGBA, bottom row first. Grey, to be multiplied by the material's colour.</summary>
        public readonly byte[] Shade;

        /// <summary>RGBA tangent-space normals.</summary>
        public readonly byte[] Normal;

        SurfacePattern(int size, Func<double, double, (double shade, double height)> at, double relief)
        {
            Size = size;
            Shade = new byte[size * size * 4];
            Normal = new byte[size * size * 4];
            var height = new double[size * size];
            for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++)
            {
                int i = y * size + x;
                double shade;
                (shade, height[i]) = at((x + 0.5) / size, (y + 0.5) / size);
                Shade[4 * i] = Shade[4 * i + 1] = Shade[4 * i + 2] = Byte(shade);
                Shade[4 * i + 3] = 255;
            }
            for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++)
            {
                double dx = height[y * size + (x + 1) % size] - height[y * size + (x + size - 1) % size];
                double dy = height[(y + 1) % size * size + x] - height[(y + size - 1) % size * size + x];
                double nx = -dx * relief, ny = -dy * relief, length = Math.Sqrt(nx * nx + ny * ny + 1);
                int i = 4 * (y * size + x);
                Normal[i] = Byte(nx / length / 2 + 0.5);
                Normal[i + 1] = Byte(ny / length / 2 + 0.5);
                Normal[i + 2] = Byte(1 / length / 2 + 0.5);
                Normal[i + 3] = 255;
            }
        }

        static byte Byte(double v) => (byte)Math.Round(Math.Max(0, Math.Min(1, v)) * 255);

        /// <summary>Grain running along u.</summary>
        public static SurfacePattern Wood() => new SurfacePattern(512, (u, v) =>
        {
            double bend = 0.035 * Noise(u, v, 2, 3, 1);
            double broad = Noise(u, v + bend, 2, 14, 2);
            double streak = Noise(u, v + bend, 3, 60, 3);
            double pore = Noise(u, v, 12, 200, 4);
            double grain = 0.45 * broad + 0.35 * streak + 0.2 * pore;
            return (1 - 0.38 * grain, -grain);
        }, 0.8);

        /// <summary>A plain weave, 32 threads each way.</summary>
        public static SurfacePattern Fabric() => new SurfacePattern(256, (u, v) =>
        {
            const int threads = 32;
            int i = (int)(u * threads), j = (int)(v * threads);
            double across = Math.Sin(Math.PI * (u * threads - i)), along = Math.Sin(Math.PI * (v * threads - j));
            bool over = (i + j) % 2 == 0;
            double height = over ? across * (0.6 + 0.4 * along) : along * (0.6 + 0.4 * across);
            double fibre = Noise(u, v, 24, 24, 5);
            return (0.8 + 0.2 * height - 0.08 * fibre, height);
        }, 1.1);

        /// <summary>Four glazed ceramic tiles with grout between them.</summary>
        public static SurfacePattern Tile() => new SurfacePattern(512, (u, v) =>
        {
            int i = (int)(u * 2), j = (int)(v * 2);
            double x = u * 2 - i, y = v * 2 - j;
            double edge = Math.Min(Math.Min(x, 1 - x), Math.Min(y, 1 - y));
            double face = Math.Max(0, Math.Min(1, (edge - 0.004) / 0.006));
            double cloud = 0.6 * Noise(u, v, 5, 5, 6 + i + 2 * j) + 0.4 * Noise(u, v, 17, 17, 11);
            double tone = 0.025 * Hash(i, j, 7);
            return (0.72 + face * (0.28 - tone - 0.07 * cloud), face);
        }, 0.5);

        /// <summary>Smooth noise in 0..1 that repeats at 1 in both directions.</summary>
        static double Noise(double u, double v, int nu, int nv, int seed)
        {
            u = (u - Math.Floor(u)) * nu;
            v = (v - Math.Floor(v)) * nv;
            int i = (int)u, j = (int)v;
            double a = u - i, b = v - j;
            a = a * a * (3 - 2 * a);
            b = b * b * (3 - 2 * b);
            int i0 = i % nu, i1 = (i + 1) % nu, j0 = j % nv, j1 = (j + 1) % nv;
            double low = Hash(i0, j0, seed) * (1 - a) + Hash(i1, j0, seed) * a;
            double high = Hash(i0, j1, seed) * (1 - a) + Hash(i1, j1, seed) * a;
            return low * (1 - b) + high * b;
        }

        static double Hash(int x, int y, int seed)
        {
            unchecked
            {
                uint h = (uint)x * 374761393u + (uint)y * 668265263u + (uint)seed * 2246822519u;
                h = (h ^ (h >> 13)) * 1274126177u;
                h = (h ^ (h >> 15)) * 2654435761u;
                return ((h ^ (h >> 16)) & 0xFFFFFF) / (double)0xFFFFFF;
            }
        }
    }
}
