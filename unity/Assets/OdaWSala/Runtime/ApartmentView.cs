using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace OdaWSala
{
    /// <summary>Draws the empty flat from the boxes Flutter computed.</summary>
    public class ApartmentView : MonoBehaviour
    {
        class Piece
        {
            public BoxData Data;
            public Transform Transform;
        }

        /// <summary>Built-in layer 4. Stops the walker; touches pass through.</summary>
        public const int BarrierLayer = 4;

        readonly List<Piece> _cuttable = new List<Piece>();
        readonly Dictionary<string, Material> _paint = new Dictionary<string, Material>();
        readonly List<Mesh> _floors = new List<Mesh>();
        readonly Dictionary<string, List<MeshRenderer>> _ground = new Dictionary<string, List<MeshRenderer>>();
        readonly Dictionary<string, DoorView> _doors = new Dictionary<string, DoorView>();
        Material _wall;
        GameObject _ceiling, _doorZones;
        Mesh _cube;

        public Bounds Bounds { get; private set; }
        public ICollection<DoorView> Doors => _doors.Values;

        public static Vector3 ToWorld(float x, float y, float z) => new Vector3(x / 100, z / 100, y / 100);

        public void Build(SceneData scene)
        {
            foreach (Transform child in transform) Destroy(child.gameObject);
            _cuttable.Clear();
            foreach (var m in _paint.Values) Destroy(m);
            _paint.Clear();
            foreach (var m in _floors) Destroy(m);
            _floors.Clear();
            _ground.Clear();
            _doors.Clear();
            if (_wall == null) _wall = Materials.New();
            if (_cube == null) _cube = PartMesh.Create("box", 1, 1, 1, 0);

            var bounds = new Bounds();
            bool first = true;
            foreach (var b in scene.solids)
            {
                var go = Box(b, _wall, transform, true);
                _cuttable.Add(new Piece { Data = b, Transform = go.transform });
                var box = new Bounds(ToWorld(b.x, b.y, b.z + b.h / 2), new Vector3(b.w, b.h, b.d) / 100);
                if (first) bounds = box;
                else bounds.Encapsulate(box);
                first = false;
            }
            Bounds = bounds;

            foreach (var b in scene.paints)
            {
                if (!_paint.TryGetValue(b.room, out var material)) _paint[b.room] = material = Materials.New();
                var go = Box(b, material, transform, false);
                _cuttable.Add(new Piece { Data = b, Transform = go.transform });
                if (b.z > 0) continue;
                // Skirting board, standing 1 cm proud of the paint.
                var skirting = new BoxData { x = b.x, y = b.y, w = b.w, d = b.d, h = 8 };
                if (b.w < b.d) skirting.w += 2;
                else skirting.d += 2;
                Box(skirting, Materials.Get("#F1EEE7", "white"), transform, false);
            }

            _ceiling = new GameObject("Ceiling");
            _ceiling.transform.SetParent(transform, false);
            foreach (var b in scene.floors)
            {
                Floor(b);
                if (b.room.StartsWith("balcony") || b.room == "threshold") continue;
                var lid = new BoxData { x = b.x, y = b.y, w = b.w, d = b.d, z = scene.ceiling, h = 5 };
                var go = Box(lid, Materials.Get("#FAFAF7", "main"), _ceiling.transform, false);
                // The sun has to reach the rooms while walking.
                go.GetComponent<MeshRenderer>().shadowCastingMode = ShadowCastingMode.Off;
            }

            foreach (var b in scene.openings) Fill(b);

            foreach (var b in scene.barriers)
            {
                var barrier = new GameObject("Barrier") { layer = BarrierLayer };
                barrier.transform.SetParent(transform, false);
                barrier.AddComponent<BoxCollider>();
                Place(barrier.transform, b, b.h);
            }

            _doorZones = new GameObject("DoorZones");
            _doorZones.transform.SetParent(transform, false);
            foreach (var b in scene.doorZones)
                Box(b, Materials.Get("#D8402F", "glass"), _doorZones.transform, false);
            _doorZones.SetActive(false);
        }

        /// <summary>Marks the floor each door needs, while a piece is being moved.</summary>
        public void ShowDoorZones(bool show)
        {
            if (_doorZones != null) _doorZones.SetActive(show);
        }

        void Floor(BoxData b)
        {
            // Flutter says what it is made of in a "floor" message.
            var go = Box(b, Materials.Get("#DDD2BF", "tile"), transform, true);
            if (!_ground.TryGetValue(b.room, out var sheets)) _ground[b.room] = sheets = new List<MeshRenderer>();
            sheets.Add(go.GetComponent<MeshRenderer>());

            // One flat sheet over the slab, with the pattern running on between rectangles.
            var size = new Vector2(b.w, b.d) / 100;
            var corner = new Vector2(b.x, b.y) / 100 - size / 2;
            var mesh = new Mesh();
            mesh.SetVertices(new[]
            {
                new Vector3(-0.5f, 0.5f, -0.5f), new Vector3(-0.5f, 0.5f, 0.5f),
                new Vector3(0.5f, 0.5f, 0.5f), new Vector3(0.5f, 0.5f, -0.5f),
            });
            mesh.SetUVs(0, new[] { corner, corner + new Vector2(0, size.y), corner + size, corner + new Vector2(size.x, 0) });
            mesh.SetTriangles(new[] { 0, 1, 2, 0, 2, 3 }, 0);
            mesh.RecalculateNormals();
            mesh.RecalculateTangents();
            mesh.RecalculateBounds();
            _floors.Add(mesh);
            go.GetComponent<MeshFilter>().sharedMesh = mesh;
        }

        public void Lay(RoomColor[] rooms)
        {
            foreach (var r in rooms)
                if (_ground.TryGetValue(r.room, out var sheets))
                    foreach (var sheet in sheets) sheet.sharedMaterial = Materials.Get(r.color, r.finish);
        }

        public void SetDoors(DoorState[] doors)
        {
            foreach (var d in doors)
                if (_doors.TryGetValue(d.id, out var view)) view.Set(d);
        }

        /// <summary>Frames, windows and the fixed half of sliding doors; leaves are DoorViews.</summary>
        void Fill(BoxData o)
        {
            const float t = 5;
            bool glazed = o.kind == "window" || o.kind == "balconyDoor";
            string color = glazed ? "#F3F3F0" : "#7A5233", finish = glazed ? "white" : "wood";
            float length = o.alongY ? o.d : o.w, thick = (o.alongY ? o.w : o.d) + 2;

            if (o.kind == "louver")
            {
                for (float z = 8; z < o.h; z += 14) Bar(o, 0, length, z, 2, 6, "#C9CCCE", "metal");
                return;
            }
            Bar(o, -(length - t) / 2, t, 0, o.h, thick, color, finish);
            Bar(o, (length - t) / 2, t, 0, o.h, thick, color, finish);
            Bar(o, 0, length, o.h - t, t, thick, color, finish);
            if (o.kind != "window")
            {
                if (o.sliding) FixedLeaf(o, length, color, finish);
                var door = new GameObject("Door").AddComponent<DoorView>();
                door.transform.SetParent(transform, false);
                door.Build(o, _cube);
                _doors[o.id] = door;
                return;
            }
            Bar(o, 0, length, 0, t, thick, color, finish);
            Bar(o, 0, t, 0, o.h, 6, color, finish);
            Bar(o, 0, length - 2 * t, t, o.h - 2 * t, 1, "#CFE6EE", "glass");
        }

        /// <summary>The track of a sliding door and the half that stays put.</summary>
        void FixedLeaf(BoxData o, float length, string color, string finish)
        {
            const float t = 5, bottom = 2, track = -2.2f;
            Bar(o, 0, length, 0, 2, (o.alongY ? o.w : o.d) + 2, color, finish);
            float leaf = length / 2, along = -leaf / 2, height = o.h - t - bottom;
            foreach (int end in new[] { -1, 1 })
                Bar(o, along + end * (leaf - t) / 2, t, bottom, height, 3.5f, color, finish, track);
            foreach (float z in new[] { bottom, bottom + height - t })
                Bar(o, along, leaf, z, t, 3.5f, color, finish, track);
            Bar(o, along, leaf - 2 * t, bottom + t, height - 2 * t, 1, "#CFE6EE", "glass", track);
        }

        void Bar(BoxData o, float along, float length, float z, float h, float thick, string color, string finish,
            float across = 0)
        {
            var b = new BoxData
            {
                x = o.x + (o.alongY ? across : along),
                y = o.y + (o.alongY ? along : across),
                z = o.z + z,
                w = o.alongY ? thick : length,
                d = o.alongY ? length : thick,
                h = h,
            };
            var go = Box(b, Materials.Get(color, finish), transform, finish == "glass");
            _cuttable.Add(new Piece { Data = b, Transform = go.transform });
        }

        GameObject Box(BoxData b, Material material, Transform parent, bool collide)
        {
            var go = new GameObject("Box");
            go.transform.SetParent(parent, false);
            go.AddComponent<MeshFilter>().sharedMesh = _cube;
            go.AddComponent<MeshRenderer>().sharedMaterial = material;
            if (collide) go.AddComponent<BoxCollider>().size = Vector3.one;
            Place(go.transform, b, b.h);
            return go;
        }

        internal static void Place(Transform t, BoxData b, float height)
        {
            t.localPosition = ToWorld(b.x, b.y, b.z + height / 2);
            t.localScale = new Vector3(b.w, height, b.d) / 100;
        }

        public void Paint(RoomColor[] rooms)
        {
            foreach (var r in rooms)
                if (_paint.TryGetValue(r.room, out var material))
                    Materials.SetColor(material, r.color);
        }

        /// <summary>
        /// Opens the flat to look in from above, with walls up to a height in cm,
        /// or closes it for walking.
        /// </summary>
        public void SetCutaway(bool cut, float wall)
        {
            foreach (var p in _cuttable)
            {
                float height = cut ? Mathf.Min(p.Data.h, wall - p.Data.z) : p.Data.h;
                p.Transform.gameObject.SetActive(height > 0);
                if (height > 0) Place(p.Transform, p.Data, height);
            }
            foreach (var door in _doors.Values) door.SetCut(cut ? wall : float.MaxValue);
            if (_ceiling != null) _ceiling.SetActive(!cut);
            if (_wall != null) Materials.SetColor(_wall, cut ? "#5B6462" : "#EDEAE3");
        }
    }
}
