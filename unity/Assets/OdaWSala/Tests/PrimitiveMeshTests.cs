using System;
using NUnit.Framework;

namespace OdaWSala.Tests
{
    public class PrimitiveMeshTests
    {
        static readonly (string, PrimitiveMesh, double)[] Meshes =
        {
            ("sharp box", PrimitiveMesh.Box(2, 1, 0.5, 0), 1),
            ("rounded box", PrimitiveMesh.Box(2, 1, 0.5, 0.05), 1),
            ("box thinner than its bevel", PrimitiveMesh.Box(2, 0.02, 0.5, 0.05), 0.02),
            ("cylinder", PrimitiveMesh.Cylinder(2, 1, 0.5), Math.PI / 4),
            ("ellipsoid", PrimitiveMesh.Ellipsoid(2, 1, 0.5), Math.PI / 6),
            ("leg", PrimitiveMesh.Cylinder(2, 1, 0.5, 0.6, 1), Math.PI / 4 * (1 + 0.6 + 0.36) / 3),
            ("cushion standing up", PrimitiveMesh.Cushion(2, 1, 0.5), 0.7),
            ("cushion on its end", PrimitiveMesh.Cushion(0.5, 1, 2), 0.7),
            ("cushion lying flat", PrimitiveMesh.Cushion(2, 0.4, 0.5), 0.28),
        };

        [Test]
        public void SurfacesAreClosedAndFaceOutwards()
        {
            foreach (var (name, mesh, expected) in Meshes)
            {
                // Signed volume is positive only if triangles face out, and is
                // right only if the surface is closed.
                double volume = 0;
                for (int i = 0; i < mesh.Triangles.Count; i += 3)
                {
                    var a = P(mesh, mesh.Triangles[i]);
                    var b = P(mesh, mesh.Triangles[i + 1]);
                    var c = P(mesh, mesh.Triangles[i + 2]);
                    volume += (a[0] * (b[1] * c[2] - b[2] * c[1])
                             + a[1] * (b[2] * c[0] - b[0] * c[2])
                             + a[2] * (b[0] * c[1] - b[1] * c[0])) / 6;
                }
                Assert.That(volume, Is.EqualTo(expected).Within(expected * (name.StartsWith("cushion") ? 0.15 : 0.04)), name);
            }
        }

        [Test]
        public void MeshesFillTheirStatedSize()
        {
            foreach (var (name, mesh, _) in Meshes)
            {
                if (name == "cushion on its end") continue; // Same shape, other way round.
                double x = 0, z = 0;
                for (int i = 0; i < mesh.VertexCount; i++)
                {
                    x = Math.Max(x, Math.Abs(P(mesh, i)[0]));
                    z = Math.Max(z, Math.Abs(P(mesh, i)[2]));
                    double nx = mesh.Normals[3 * i], ny = mesh.Normals[3 * i + 1], nz = mesh.Normals[3 * i + 2];
                    Assert.That(nx * nx + ny * ny + nz * nz, Is.EqualTo(1).Within(1e-4), name);
                }
                Assert.That(x, Is.EqualTo(1).Within(1e-5), name);
                Assert.That(z, Is.EqualTo(0.25).Within(1e-5), name);
            }
        }

        [Test]
        public void EveryVertexHasATextureCoordinate()
        {
            foreach (var (name, mesh, _) in Meshes)
                Assert.That(mesh.Uvs.Count, Is.EqualTo(mesh.VertexCount * 2), name);
        }

        [Test]
        public void PatternsRepeatWithoutASeam()
        {
            foreach (var p in new[]
            {
                SurfacePattern.Wood(), SurfacePattern.Fabric(), SurfacePattern.Tile(), SurfacePattern.Leather(),
                SurfacePattern.Marble(), SurfacePattern.MarbleTile(), SurfacePattern.Brushed(), SurfacePattern.Planks(),
                SurfacePattern.Herringbone(), SurfacePattern.Terrazzo(), SurfacePattern.Checker(),
                SurfacePattern.Cement(), SurfacePattern.Concrete(),
            })
            {
                double inside = 0, seam = 0;
                for (int y = 0; y < p.Size; y++)
                {
                    seam += Math.Abs(p.Shade[4 * (y * p.Size)] - p.Shade[4 * (y * p.Size + p.Size - 1)]);
                    for (int x = 1; x < p.Size; x++)
                        inside = Math.Max(inside, Math.Abs(p.Shade[4 * (y * p.Size + x)] - p.Shade[4 * (y * p.Size + x - 1)]));
                }
                Assert.That(seam / p.Size, Is.LessThanOrEqualTo(inside));
            }
        }

        static double[] P(PrimitiveMesh m, int i) =>
            new double[] { m.Vertices[3 * i], m.Vertices[3 * i + 1], m.Vertices[3 * i + 2] };
    }
}
