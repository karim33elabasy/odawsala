using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace Farsh
{
    /// <summary>Draws the empty flat from the boxes Flutter computed.</summary>
    public class ApartmentView : MonoBehaviour
    {
        class Piece
        {
            public BoxData Data;
            public Transform Transform;
        }

        const float CutHeight = 120;

        readonly List<Piece> _cuttable = new List<Piece>();
        readonly Dictionary<string, Material> _paint = new Dictionary<string, Material>();
        Material _wall;
        GameObject _ceiling;
        Mesh _cube;

        public Bounds Bounds { get; private set; }

        public static Vector3 ToWorld(float x, float y, float z) => new Vector3(x / 100, z / 100, y / 100);

        public void Build(SceneData scene)
        {
            foreach (Transform child in transform) Destroy(child.gameObject);
            _cuttable.Clear();
            foreach (var m in _paint.Values) Destroy(m);
            _paint.Clear();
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
            }

            _ceiling = new GameObject("Ceiling");
            _ceiling.transform.SetParent(transform, false);
            foreach (var b in scene.floors)
            {
                Box(b, Materials.Get(FloorColor(b.room), "wood"), transform, true);
                if (b.room.StartsWith("balcony") || b.room == "threshold") continue;
                var lid = new BoxData { x = b.x, y = b.y, w = b.w, d = b.d, z = scene.ceiling, h = 5 };
                var go = Box(lid, Materials.Get("#FAFAF7", "main"), _ceiling.transform, false);
                // The sun has to reach the rooms while walking.
                go.GetComponent<MeshRenderer>().shadowCastingMode = ShadowCastingMode.Off;
            }

            foreach (var b in scene.openings) Fill(b);
        }

        static string FloorColor(string room)
        {
            if (room.StartsWith("bedroom")) return "#C79F72";
            if (room.StartsWith("kitchen") || room.StartsWith("bathroom") || room.StartsWith("utility")) return "#CBD3D2";
            if (room.StartsWith("shaft")) return "#7C8381";
            return "#DDD2BF";
        }

        /// <summary>
        /// Frames and glass. Doors get a frame but no leaf, because the plan
        /// does not say which way they swing.
        /// </summary>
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
            if (!glazed) return;
            Bar(o, 0, length, 0, o.kind == "window" ? t : 2, thick, color, finish);
            Bar(o, 0, t, 0, o.h, 6, color, finish);
            Bar(o, 0, length - 2 * t, t, o.h - 2 * t, 1, "#CFE6EE", "glass");
        }

        void Bar(BoxData o, float along, float length, float z, float h, float thick, string color, string finish)
        {
            var b = new BoxData
            {
                x = o.x + (o.alongY ? 0 : along),
                y = o.y + (o.alongY ? along : 0),
                z = o.z + z,
                w = o.alongY ? thick : length,
                d = o.alongY ? length : thick,
                h = h,
            };
            // Glass blocks walking except in the balcony door.
            bool solid = finish == "glass" && o.kind != "balconyDoor";
            var go = Box(b, Materials.Get(color, finish), transform, solid);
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

        static void Place(Transform t, BoxData b, float height)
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

        /// <summary>Cuts the walls low to look in from above, or shows them whole.</summary>
        public void SetCutaway(bool cut)
        {
            foreach (var p in _cuttable)
            {
                float height = cut ? Mathf.Min(p.Data.h, CutHeight - p.Data.z) : p.Data.h;
                p.Transform.gameObject.SetActive(height > 0);
                if (height > 0) Place(p.Transform, p.Data, height);
            }
            if (_ceiling != null) _ceiling.SetActive(!cut);
            if (_wall != null) Materials.SetColor(_wall, cut ? "#5B6462" : "#EDEAE3");
        }
    }
}
