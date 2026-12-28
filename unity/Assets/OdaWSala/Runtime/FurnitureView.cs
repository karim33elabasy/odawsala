using System.Collections.Generic;
using System.Linq;
using UnityEngine;
using UnityEngine.Rendering;

namespace OdaWSala
{
    /// <summary>One piece of furniture, assembled from the parts Flutter sends.</summary>
    public class FurnitureView : MonoBehaviour
    {
        static readonly int BaseColor = Shader.PropertyToID("_BaseColor");

        readonly List<Mesh> _meshes = new List<Mesh>();
        readonly List<MeshRenderer> _renderers = new List<MeshRenderer>();
        GameObject _marker;
        MaterialPropertyBlock _warning;

        public string Id { get; private set; }

        public void Build(Message m)
        {
            Id = m.id;
            Clear();
            var groups = new Dictionary<Material, List<CombineInstance>>();
            var size = new Bounds();
            var solids = new List<Bounds>();
            for (int i = 0; i < m.parts.Length; i++)
            {
                var p = m.parts[i];
                var centre = ApartmentView.ToWorld(p.x, p.y, p.z + p.h / 2);
                var extent = new Vector3(p.w, p.h, p.d) / 100;
                if (i == 0) size = new Bounds(centre, extent);
                else size.Encapsulate(new Bounds(centre, extent));

                var material = Materials.Get(p.color, p.finish);
                if (!groups.TryGetValue(material, out var list)) groups[material] = list = new List<CombineInstance>();
                list.Add(new CombineInstance
                {
                    mesh = PartMesh.Create(p.kind, extent.x, extent.y, extent.z, p.bevel / 100),
                    transform = Matrix4x4.Translate(centre),
                });
                solids.Add(new Bounds(centre, extent));
            }

            // Handles, slats and the like lie within or on bigger parts and need no collider.
            var kept = new List<Bounds>();
            foreach (var solid in solids.OrderByDescending(b => b.size.x * b.size.y * b.size.z))
            {
                if (kept.Any(k => Covers(k, solid))) continue;
                kept.Add(solid);
                var box = gameObject.AddComponent<BoxCollider>();
                box.center = solid.center;
                box.size = solid.size;
                box.isTrigger = m.rug; // Rugs can be picked but not bumped into.
            }

            foreach (var group in groups)
            {
                bool large = group.Value.Sum(c => c.mesh.vertexCount) > ushort.MaxValue;
                var mesh = new Mesh { indexFormat = large ? IndexFormat.UInt32 : IndexFormat.UInt16 };
                mesh.CombineMeshes(group.Value.ToArray());
                foreach (var c in group.Value) Destroy(c.mesh);
                _meshes.Add(mesh);
                _renderers.Add(Child("Part", mesh, group.Key));
            }

            var foot = new Vector3(size.size.x + 0.08f, 0.012f, size.size.z + 0.08f);
            var plate = PartMesh.Create("box", foot.x, foot.y, foot.z, 0);
            _meshes.Add(plate);
            var marker = Child("Selected", plate, Materials.Get("#E0713F", "main"));
            marker.transform.localPosition = new Vector3(size.center.x, size.min.y + 0.004f, size.center.z);
            _marker = marker.gameObject;
            _marker.SetActive(false);
        }

        static bool Covers(Bounds big, Bounds small)
        {
            big.Expand(0.06f);
            return big.Contains(small.min) && big.Contains(small.max);
        }

        MeshRenderer Child(string label, Mesh mesh, Material material)
        {
            var go = new GameObject(label);
            go.transform.SetParent(transform, false);
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            var r = go.AddComponent<MeshRenderer>();
            r.sharedMaterial = material;
            return r;
        }

        public void Pose(Message m)
        {
            // Turns are counter-clockwise on the plan; Unity's yaw is clockwise.
            transform.SetLocalPositionAndRotation(
                ApartmentView.ToWorld(m.x, m.y, m.z),
                Quaternion.Euler(0, -90 * m.turns, 0));
            if (_warning == null)
            {
                _warning = new MaterialPropertyBlock();
                _warning.SetColor(BaseColor, new Color(0.85f, 0.2f, 0.15f));
            }
            foreach (var r in _renderers) r.SetPropertyBlock(m.ok ? null : _warning);
        }

        public void SetSelected(bool selected)
        {
            if (_marker != null) _marker.SetActive(selected);
        }

        void Clear()
        {
            foreach (var c in GetComponents<BoxCollider>()) Destroy(c);
            foreach (Transform child in transform) Destroy(child.gameObject);
            foreach (var mesh in _meshes) Destroy(mesh);
            _meshes.Clear();
            _renderers.Clear();
        }

        void OnDestroy()
        {
            foreach (var mesh in _meshes) Destroy(mesh);
        }
    }
}
