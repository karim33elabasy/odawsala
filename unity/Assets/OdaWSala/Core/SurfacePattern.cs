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

        /// <summary>Fine pebbled hide.</summary>
        public static SurfacePattern Leather() => new SurfacePattern(256, (u, v) =>
        {
            var (near, next, _) = Cells(u, v, 40, 8);
            double crease = Clamp((next - near) * 3);
            return (0.86 + 0.14 * crease - 0.06 * Noise(u, v, 4, 4, 9), crease);
        }, 0.7);

        /// <summary>Soft clouds with thin darker veins.</summary>
        public static SurfacePattern Marble() => new SurfacePattern(512, (u, v) => (Veins(u, v, 21), 0), 0);

        static double Veins(double u, double v, int seed)
        {
            double bend = Noise(u, v, 4, 4, seed) + 0.5 * Noise(u, v, 9, 9, seed + 1) + 0.25 * Noise(u, v, 21, 21, seed + 2);
            double wide = Math.Abs(Math.Sin(Math.PI * (u + v + 1.6 * bend)));
            double thin = Math.Abs(Math.Sin(Math.PI * (2 * u - v + 2.1 * bend)));
            double vein = 0.24 * Math.Pow(1 - wide, 7) + 0.14 * Math.Pow(1 - thin, 14);
            return 1 - vein - 0.05 * Noise(u, v, 6, 6, seed + 3);
        }

        /// <summary>Four polished marble slabs, each with its own veins.</summary>
        public static SurfacePattern MarbleTile() => new SurfacePattern(512, (u, v) =>
        {
            int i = (int)(u * 2), j = (int)(v * 2);
            double face = Face(u * 2 - i, v * 2 - j, 0.003);
            return (face * Veins(u, v, 31 + 5 * i + 11 * j) + (1 - face) * 0.7, face);
        }, 0.4);

        /// <summary>Fine streaks along u, as on brushed steel.</summary>
        public static SurfacePattern Brushed() => new SurfacePattern(256, (u, v) =>
        {
            double streak = 0.6 * Noise(u, v, 2, 128, 41) + 0.4 * Noise(u, v, 5, 64, 42);
            return (0.88 + 0.12 * streak, streak);
        }, 0.4);

        /// <summary>Eight rows of long boards with staggered ends.</summary>
        public static SurfacePattern Planks() => new SurfacePattern(512, (u, v) =>
        {
            const int rows = 8;
            int row = (int)(v * rows);
            double start = row % 2 * 0.5 + 0.3 * Hash(row, 0, 51);
            double along = u - start;
            along -= Math.Floor(along);
            return Board(along, v * rows - row, 8, row);
        }, 0.7);

        /// <summary>Boards four times as long as wide, in interlocking zigzags.</summary>
        public static SurfacePattern Herringbone() => new SurfacePattern(512, (u, v) =>
        {
            const int n = 4, cells = 2 * n;
            double x = u * cells, y = v * cells;
            int i = (int)x, j = (int)y, k = (i - j + cells) % cells;
            if (k < n) return Board((k + x - i) / n, y - j, n, (i - k + cells) % cells + cells * j);
            int step = cells - 1 - k;
            return Board((step + y - j) / n, x - i, n, 100 + i + cells * ((j - step + cells) % cells));
        }, 0.7);

        /// <summary>A point on one board: how far along and across it, in 0..1.</summary>
        static (double, double) Board(double along, double across, double ratio, int id)
        {
            double edge = Math.Min(Math.Min(along, 1 - along) * ratio, Math.Min(across, 1 - across));
            double face = Clamp((edge - 0.008) / 0.02);
            double shift = Hash(id, 1, 52);
            double bend = 0.12 * Noise(along, shift, 3, 5, 53);
            double grain = 0.55 * Noise(along, across / 3 + shift + bend, 3, 14, 54)
                + 0.45 * Noise(along, across / 3 + shift + bend, 5, 60, 55);
            double tone = 0.86 + 0.14 * Hash(id, 2, 56);
            return (tone * (1 - 0.2 * grain) * (0.55 + 0.45 * face), face - 0.12 * grain);
        }

        /// <summary>Stone chips of several sizes set in cement.</summary>
        public static SurfacePattern Terrazzo() => new SurfacePattern(512, (u, v) =>
        {
            double shade = 0.9 - 0.04 * Noise(u, v, 9, 9, 61);
            foreach (var (cells, size, seed) in new[] { (60, 0.3, 62), (26, 0.33, 63), (13, 0.3, 64) })
            {
                var (near, _, chip) = Cells(u, v, cells, seed);
                if (near > size * (0.4 + 0.6 * Hash(chip, 3, seed))) continue;
                double tone = Hash(chip, 4, seed);
                shade = tone < 0.35 ? 0.42 + 0.5 * tone : tone < 0.7 ? 0.68 : 1;
            }
            return (shade, 0);
        }, 0);

        /// <summary>Light and dark tiles, two by two.</summary>
        public static SurfacePattern Checker() => new SurfacePattern(512, (u, v) =>
        {
            int i = (int)(u * 2), j = (int)(v * 2);
            double face = Face(u * 2 - i, v * 2 - j, 0.004);
            double cloud = 0.05 * Noise(u, v, 7, 7, 71 + i);
            double tone = (i + j) % 2 == 0 ? 0.16 + cloud : 1 - cloud;
            return (face * tone + (1 - face) * 0.5, face);
        }, 0.5);

        /// <summary>Old Egyptian cement tiles: rings across the corners around a star.</summary>
        public static SurfacePattern Cement() => new SurfacePattern(512, (u, v) =>
        {
            int i = (int)(u * 2), j = (int)(v * 2);
            double x = u * 2 - i, y = v * 2 - j;
            double cx = Math.Min(x, 1 - x), cy = Math.Min(y, 1 - y), corner = Math.Sqrt(cx * cx + cy * cy);
            double dx = x - 0.5, dy = y - 0.5, middle = Math.Sqrt(dx * dx + dy * dy);
            double star = 0.17 + 0.075 * Math.Cos(8 * Math.Atan2(dy, dx));
            double tone = 1;
            if (corner < 0.4) tone = 0.5;
            if (corner < 0.33) tone = 0.92;
            if (corner < 0.2) tone = 0.36;
            if (middle < star + 0.05) tone = 0.7;
            if (middle < star) tone = 0.36;
            if (middle < 0.07) tone = 1;
            double face = Face(x, y, 0.004);
            tone *= 1 - 0.1 * Noise(u, v, 14, 14, 81);
            return (face * tone + (1 - face) * 0.45, face);
        }, 0.4);

        /// <summary>Trowelled cement with faint clouds.</summary>
        public static SurfacePattern Concrete() => new SurfacePattern(512, (u, v) =>
        {
            double cloud = 0.5 * Noise(u, v, 4, 4, 91) + 0.3 * Noise(u, v, 11, 11, 92) + 0.2 * Noise(u, v, 60, 60, 93);
            return (0.8 + 0.2 * cloud, cloud);
        }, 0.4);

        /// <summary>1 on a tile, falling to 0 in the joint around it.</summary>
        static double Face(double x, double y, double joint) =>
            Clamp((Math.Min(Math.Min(x, 1 - x), Math.Min(y, 1 - y)) - joint) / 0.006);

        static double Clamp(double v) => Math.Max(0, Math.Min(1, v));

        /// <summary>
        /// Distances to the nearest and second nearest of points scattered one per
        /// cell, and the number of the nearest. Repeats at 1.
        /// </summary>
        static (double near, double next, int id) Cells(double u, double v, int cells, int seed)
        {
            double x = u * cells, y = v * cells, near = 9, next = 9;
            int i = (int)x, j = (int)y, id = 0;
            for (int a = i - 1; a <= i + 1; a++)
            for (int b = j - 1; b <= j + 1; b++)
            {
                int ca = (a + cells) % cells, cb = (b + cells) % cells;
                double px = a + Hash(ca, cb, seed) - x, py = b + Hash(ca, cb, seed + 100) - y;
                double distance = Math.Sqrt(px * px + py * py);
                if (distance < near)
                {
                    next = near;
                    near = distance;
                    id = ca + cells * cb;
                }
                else if (distance < next) next = distance;
            }
            return (near, next, id);
        }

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
