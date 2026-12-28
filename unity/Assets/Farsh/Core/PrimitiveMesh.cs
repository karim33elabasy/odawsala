using System;
using System.Collections.Generic;

namespace Farsh
{
    /// <summary>
    /// Vertex data for the three furniture primitives, centred on the origin.
    /// Free of UnityEngine so it can be tested without an editor licence.
    /// Triangles wind clockwise seen from outside, as Unity expects.
    /// </summary>
    public sealed class PrimitiveMesh
    {
        public readonly List<float> Vertices = new List<float>();
        public readonly List<float> Normals = new List<float>();
        public readonly List<int> Triangles = new List<int>();

        public int VertexCount => Vertices.Count / 3;

        const int BevelSteps = 3;
        const int Sides = 24;

        int Add(double x, double y, double z, double nx, double ny, double nz)
        {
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
                    index[i, j] = mesh.Add(p[0], p[1], p[2], n[0], n[1], n[2]);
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

        /// <summary>An upright, possibly oval, cylinder.</summary>
        public static PrimitiveMesh Cylinder(double width, double height, double depth)
        {
            var mesh = new PrimitiveMesh();
            var side = new int[Sides + 1, 2];
            int top = mesh.Add(0, height / 2, 0, 0, 1, 0), bottom = mesh.Add(0, -height / 2, 0, 0, -1, 0);
            int lastTop = -1, lastBottom = -1;
            for (int i = 0; i <= Sides; i++)
            {
                double a = 2 * Math.PI * i / Sides, x = Math.Cos(a) * width / 2, z = Math.Sin(a) * depth / 2;
                double nx = Math.Cos(a) * depth, nz = Math.Sin(a) * width;
                side[i, 0] = mesh.Add(x, -height / 2, z, nx, 0, nz);
                side[i, 1] = mesh.Add(x, height / 2, z, nx, 0, nz);
                int t = mesh.Add(x, height / 2, z, 0, 1, 0), b = mesh.Add(x, -height / 2, z, 0, -1, 0);
                if (i > 0)
                {
                    mesh.Face(top, lastTop, t);
                    mesh.Face(bottom, lastBottom, b);
                }
                lastTop = t;
                lastBottom = b;
            }
            mesh.Grid(side);
            return mesh;
        }

        public static PrimitiveMesh Ellipsoid(double width, double height, double depth)
        {
            const int rings = 14;
            var mesh = new PrimitiveMesh();
            var index = new int[rings + 1, Sides + 1];
            for (int i = 0; i <= rings; i++)
            for (int j = 0; j <= Sides; j++)
            {
                double t = Math.PI * i / rings, a = 2 * Math.PI * j / Sides;
                double x = Math.Sin(t) * Math.Cos(a), y = Math.Cos(t), z = Math.Sin(t) * Math.Sin(a);
                index[i, j] = mesh.Add(
                    x * width / 2, y * height / 2, z * depth / 2,
                    x / width, y / height, z / depth);
            }
            mesh.Grid(index);
            return mesh;
        }
    }
}
