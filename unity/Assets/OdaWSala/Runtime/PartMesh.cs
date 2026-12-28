using UnityEngine;

namespace OdaWSala
{
    static class PartMesh
    {
        public static Mesh Create(string kind, float width, float height, float depth, float bevel)
        {
            var data = kind switch
            {
                "cylinder" => PrimitiveMesh.Cylinder(width, height, depth),
                "shade" => PrimitiveMesh.Cylinder(width, height, depth, 1, 0.62),
                "leg" => PrimitiveMesh.Cylinder(width, height, depth, 0.6, 1),
                "cushion" => PrimitiveMesh.Cushion(width, height, depth),
                "ellipsoid" => PrimitiveMesh.Ellipsoid(width, height, depth),
                _ => PrimitiveMesh.Box(width, height, depth, bevel),
            };
            var mesh = new Mesh();
            mesh.SetVertices(ToVectors(data.Vertices));
            mesh.SetNormals(ToVectors(data.Normals));
            var uvs = new Vector2[data.VertexCount];
            for (int i = 0; i < uvs.Length; i++) uvs[i] = new Vector2(data.Uvs[2 * i], data.Uvs[2 * i + 1]);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(data.Triangles, 0);
            mesh.RecalculateTangents();
            mesh.RecalculateBounds();
            return mesh;
        }

        static Vector3[] ToVectors(System.Collections.Generic.List<float> flat)
        {
            var result = new Vector3[flat.Count / 3];
            for (int i = 0; i < result.Length; i++)
                result[i] = new Vector3(flat[3 * i], flat[3 * i + 1], flat[3 * i + 2]);
            return result;
        }
    }
}
