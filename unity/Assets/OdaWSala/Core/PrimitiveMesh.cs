using System;
using System.Collections.Generic;

namespace OdaWSala
{
    /// <summary>
    /// Vertex data for the furniture primitives, centred on the origin. Texture
    /// coordinates are in the same unit as the size, with u along the longer side.
    /// Free of UnityEngine so it can be tested without an editor licence.
    /// Triangles wind clockwise seen from outside, as Unity expects.
    /// </summary>
    public sealed class PrimitiveMesh
    {
        public readonly List<float> Vertices = new List<float>();
        public readonly List<float> Normals = new List<float>();
        public readonly List<float> Uvs = new List<float>();
        public readonly List<int> Triangles = new List<int>();

        public int VertexCount => Vertices.Count / 3;

        const int BevelSteps = 3;
        const int Sides = 24;

        int Add(double x, double y, double z, double nx, double ny, double nz, double u, double v)
        {
            Uvs.Add((float)u);
            Uvs.Add((float)v);
            double length = Math.Sqrt(nx * nx + ny * ny + nz * nz);
            Vertices.Add((float)x);
            Vertices.Add((float)y);
            Vertices.Add((float)z);
            Normals.Add((float)(nx / length));
            Normals.Add((float)(ny / length));
            Normals.Add((float)(nz / length));
            return VertexCount - 1;
        }

        /// <summary>Adds a triangle, flipping it if it would face inwards.</summary>
        void Face(int a, int b, int c)
        {
            double abx = V(b, 0) - V(a, 0), aby = V(b, 1) - V(a, 1), abz = V(b, 2) - V(a, 2);
            double acx = V(c, 0) - V(a, 0), acy = V(c, 1) - V(a, 1), acz = V(c, 2) - V(a, 2);
            double x = aby * acz - abz * acy, y = abz * acx - abx * acz, z = abx * acy - aby * acx;
            if (x * x + y * y + z * z < 1e-20) return;
            double facing = 0;
            foreach (int i in new[] { a, b, c })
                facing += x * Normals[3 * i] + y * Normals[3 * i + 1] + z * Normals[3 * i + 2];
            Triangles.Add(a);
            Triangles.Add(facing >= 0 ? b : c);
            Triangles.Add(facing >= 0 ? c : b);
        }

        double V(int vertex, int axis) => Vertices[3 * vertex + axis];

        void Grid(int[,] index)
        {
            for (int i = 0; i + 1 < index.GetLength(0); i++)
            for (int j = 0; j + 1 < index.GetLength(1); j++)
            {
                Face(index[i, j], index[i, j + 1], index[i + 1, j + 1]);
                Face(index[i, j], index[i + 1, j + 1], index[i + 1, j]);
            }
        }

        /// <summary>A box with edges rounded by <paramref name="bevel"/>.</summary>
        public static PrimitiveMesh Box(double width, double height, double depth, double bevel)
        {
            var mesh = new PrimitiveMesh();
            double[] half = { width / 2, height / 2, depth / 2 };
            double r = Math.Max(0, Math.Min(bevel, Math.Min(half[0], Math.Min(half[1], half[2])) * 0.98));

            for (int axis = 0; axis < 3; axis++)
            for (int sign = -1; sign <= 1; sign += 2)
            {
                int u = (axis + 1) % 3, v = (axis + 2) % 3;
                double[] us = Stops(half[u], r), vs = Stops(half[v], r);
                var index = new int[us.Length, vs.Length];
                for (int i = 0; i < us.Length; i++)
                for (int j = 0; j < vs.Length; j++)
                {
                    var p = new double[3];
                    p[axis] = sign * half[axis];
                    p[u] = us[i];
                    p[v] = vs[j];
                    var n = new double[3];
                    if (r <= 0)
                    {
                        n[axis] = sign;
                    }
                    else
                    {
                        // Push the corner region of the cube onto a sphere of radius r.
                        double length = 0;
                        var core = new double[3];
                        for (int k = 0; k < 3; k++)
                        {
                            core[k] = Math.Max(-(half[k] - r), Math.Min(half[k] - r, p[k]));
                            n[k] = p[k] - core[k];
                            length += n[k] * n[k];
                        }
                        length = Math.Sqrt(length);
                        for (int k = 0; k < 3; k++) p[k] = core[k] + n[k] / length * r;
                    }
                    index[i, j] = half[u] >= half[v]
                        ? mesh.Add(p[0], p[1], p[2], n[0], n[1], n[2], p[u], p[v])
                        : mesh.Add(p[0], p[1], p[2], n[0], n[1], n[2], p[v], p[u]);
                }
                mesh.Grid(index);
            }
            return mesh;
        }

        static double[] Stops(double half, double r)
        {
            if (r <= 0) return new[] { -half, half };
            var stops = new double[2 * (BevelSteps + 1)];
            for (int i = 0; i <= BevelSteps; i++)
            {
                // Even angles along the arc rather than even distances.
                double t = r * Math.Tan(Math.PI / 4 * (1 - (double)i / BevelSteps));
                stops[i] = -(half - r) - t;
                stops[stops.Length - 1 - i] = half - r + t;
            }
            return stops;
        }

        /// <summary>
        /// An upright, possibly oval, cylinder. <paramref name="bottom"/> and
        /// <paramref name="top"/> scale its ends, for lampshades and turned legs.
        /// </summary>
        public static PrimitiveMesh Cylinder(double width, double height, double depth, double bottom = 1, double top = 1)
        {
            double lean = (bottom - top) * width * depth / 2 / height;
            var mesh = new PrimitiveMesh();
            var side = new int[Sides + 1, 2];
            int lid = mesh.Add(0, height / 2, 0, 0, 1, 0, 0, 0), centre = mesh.Add(0, -height / 2, 0, 0, -1, 0, 0, 0);
            int lastTop = -1, lastBottom = -1;
            for (int i = 0; i <= Sides; i++)
            {
                double a = 2 * Math.PI * i / Sides, x = Math.Cos(a) * width / 2, z = Math.Sin(a) * depth / 2;
                double nx = Math.Cos(a) * depth, nz = Math.Sin(a) * width;
                side[i, 0] = mesh.Add(x * bottom, -height / 2, z * bottom, nx, lean, nz, -height / 2, a * width / 2);
                side[i, 1] = mesh.Add(x * top, height / 2, z * top, nx, lean, nz, height / 2, a * width / 2);
                int t = mesh.Add(x * top, height / 2, z * top, 0, 1, 0, x * top, z * top);
                int b = mesh.Add(x * bottom, -height / 2, z * bottom, 0, -1, 0, x * bottom, z * bottom);
                if (i > 0)
                {
                    mesh.Face(lid, lastTop, t);
                    mesh.Face(centre, lastBottom, b);
                }
                lastTop = t;
                lastBottom = b;
            }
            mesh.Grid(side);
            return mesh;
        }

        public static PrimitiveMesh Ellipsoid(double width, double height, double depth) =>
            Rounded(width, height, depth, 1, 1, 14, Sides);

        /// <summary>A stuffed cushion: full in the middle, thin at the seam.</summary>
        public static PrimitiveMesh Cushion(double width, double height, double depth)
        {
            // The seam runs round the two longer sides.
            double thin = Math.Min(width, Math.Min(height, depth));
            if (thin == height) return Rounded(width, height, depth, 0.62, 0.3, 14, 40);
            return thin == depth
                ? Rounded(width, depth, height, 0.62, 0.3, 14, 40).Tipped(1, 2)
                : Rounded(height, width, depth, 0.62, 0.3, 14, 40).Tipped(0, 1);
        }

        /// <summary>Swaps two axes and turns the triangles back to face out.</summary>
        PrimitiveMesh Tipped(int a, int b)
        {
            foreach (var list in new[] { Vertices, Normals })
                for (int i = 0; i < list.Count; i += 3)
                    (list[i + a], list[i + b]) = (list[i + b], list[i + a]);
            for (int i = 0; i < Triangles.Count; i += 3)
                (Triangles[i + 1], Triangles[i + 2]) = (Triangles[i + 2], Triangles[i + 1]);
            return this;
        }

        /// <summary>
        /// A superellipsoid. Exponents of 1 give an ellipsoid; smaller ones square
        /// off the profile (<paramref name="side"/>) or the outline (<paramref name="plan"/>).
        /// </summary>
        static PrimitiveMesh Rounded(double width, double height, double depth, double side, double plan, int rings, int sides)
        {
            var mesh = new PrimitiveMesh();
            var index = new int[rings + 1, sides + 1];
            for (int i = 0; i <= rings; i++)
            for (int j = 0; j <= sides; j++)
            {
                double t = Math.PI * i / rings, a = 2 * Math.PI * j / sides;
                double st = Math.Sin(t), ct = Math.Cos(t), sa = Math.Sin(a), ca = Math.Cos(a);
                double x = Pow(st, side) * Pow(ca, plan), y = Pow(ct, side), z = Pow(st, side) * Pow(sa, plan);
                index[i, j] = mesh.Add(
                    x * width / 2, y * height / 2, z * depth / 2,
                    Pow(st, 2 - side) * Pow(ca, 2 - plan) / width,
                    Pow(ct, 2 - side) / height,
                    Pow(st, 2 - side) * Pow(sa, 2 - plan) / depth,
                    x * width / 2, z * depth / 2);
            }
            mesh.Grid(index);
            return mesh;
        }

        static double Pow(double v, double exponent) =>
            Math.Abs(v) < 1e-9 ? 0 : Math.Sign(v) * Math.Pow(Math.Abs(v), exponent);
    }
}
