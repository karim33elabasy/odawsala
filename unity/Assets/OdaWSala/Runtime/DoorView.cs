using System.Collections.Generic;
using UnityEngine;

namespace OdaWSala
{
    /// <summary>
    /// The moving leaf of a door. A hinged leaf turns about its corner, a sliding
    /// one runs along the wall. Its local x runs along the closed leaf.
    /// </summary>
    public class DoorView : MonoBehaviour
    {
        const float Frame = 5, Seconds = 0.65f, OpenAngle = 88;
        const int WalkerLayer = 2;

        readonly List<(Transform part, BoxData data)> _parts = new List<(Transform, BoxData)>();
        BoxData _opening;
        BoxCollider _collider;
        Transform _leaf;
        Vector3 _hinge, _shut, _slid;
        float _shutYaw, _turn, _at, _leafWidth, _leafHeight;
        bool _open;

        public string Id => _opening.id;

        /// <summary>The middle of the doorway, on the floor.</summary>
        public Vector3 Doorway => ApartmentView.ToWorld(_opening.x, _opening.y, 0);

        float Length => _opening.alongY ? _opening.d : _opening.w;
        float Thick => _opening.alongY ? _opening.w : _opening.d;

        public void Build(BoxData opening, Mesh cube)
        {
            _opening = opening;
            _leaf = new GameObject("Leaf").transform;
            _leaf.SetParent(transform, false);
            bool glazed = opening.kind == "balconyDoor";
            _leafWidth = opening.sliding ? Length / 2 : Length - 2 * Frame - 0.8f;
            _leafHeight = opening.h - Frame - (opening.sliding ? 2 : 1.2f);
            float bottom = opening.sliding ? 2 : 0.8f;
            if (glazed) Glazed(cube, bottom, opening.sliding ? 3.5f : 4.5f);
            else Panelled(cube, bottom);

            _collider = _leaf.gameObject.AddComponent<BoxCollider>();
            SetCut(float.MaxValue);
            Set(new DoorState { end = false, positive = true });
        }

        void Glazed(Mesh cube, float bottom, float thick)
        {
            const string color = "#F3F3F0", finish = "white";
            float side = (_leafWidth - Frame) / 2;
            Part(cube, -side, 0, bottom, Frame, thick, _leafHeight, color, finish);
            Part(cube, side, 0, bottom, Frame, thick, _leafHeight, color, finish);
            Part(cube, 0, 0, bottom, _leafWidth, thick, Frame, color, finish);
            Part(cube, 0, 0, bottom + _leafHeight - Frame, _leafWidth, thick, Frame, color, finish);
            Part(cube, 0, 0, bottom + Frame, _leafWidth - 2 * Frame, 1, _leafHeight - 2 * Frame, "#CFE6EE", "glass");
            // The pull is by the edge that meets the frame.
            Part(cube, side, 0, 95, 2, thick + 2, 24, "#3A3D40", "metal");
        }

        void Panelled(Mesh cube, float bottom)
        {
            const string color = "#8A5F3D", finish = "wood";
            Part(cube, 0, 0, bottom, _leafWidth, 3.6f, _leafHeight, color, finish);
            // Two raised panels showing on both faces, each with a sunk border.
            float width = _leafWidth - 26, low = 62, high = _leafHeight - low - 42;
            foreach (var (z, h) in new[] { (14f, low), (14f + low + 14, high) })
            {
                Part(cube, 0, 0, bottom + z, width, 4, h, "#6B472C", finish);
                Part(cube, 0, 0, bottom + z + 3, width - 6, 5, h - 6, color, finish);
            }
            float at = _leafWidth / 2 - 6;
            Part(cube, at, 0, 96, 4, 4.8f, 20, "#C9CCCE", "metal");
            Part(cube, at, 0, 108, 1.8f, 12, 1.8f, "#C9CCCE", "metal");
            foreach (int face in new[] { -1, 1 })
                Part(cube, at - 5, face * 6, 107.8f, 12, 1.6f, 2.2f, "#C9CCCE", "metal");
        }

        void Part(Mesh cube, float x, float y, float z, float w, float d, float h, string color, string finish)
        {
            var go = new GameObject("Part");
            go.transform.SetParent(_leaf, false);
            go.AddComponent<MeshFilter>().sharedMesh = cube;
            go.AddComponent<MeshRenderer>().sharedMaterial = Materials.Get(color, finish);
            _parts.Add((go.transform, new BoxData { x = x, y = y, z = z, w = w, d = d, h = h }));
        }

        public void Set(DoorState state)
        {
            _open = state.open;
            var along = _opening.alongY ? Vector3.forward : Vector3.right;
            var across = _opening.alongY ? Vector3.right : Vector3.forward;
            var centre = ApartmentView.ToWorld(_opening.x, _opening.y, _opening.z);
            if (_opening.sliding)
            {
                // The other leaf is fixed on the lower half, on the near track.
                _hinge = centre;
                _shutYaw = Yaw(along);
                _turn = 0;
                float track = Vector3.Dot(Quaternion.Euler(0, _shutYaw, 0) * Vector3.forward, across) * 2.2f;
                _shut = new Vector3(_leafWidth / 2, 0, track) / 100;
                _slid = new Vector3(-_leafWidth / 2 + 7, 0, track) / 100;
            }
            else
            {
                var closed = state.end ? -along : along;
                var opened = state.positive ? across : -across;
                _hinge = centre - closed * ((Length / 2 - Frame - 0.4f) / 100) + opened * (Thick / 200);
                _shutYaw = Yaw(closed);
                _turn = Mathf.Sign(Mathf.DeltaAngle(_shutYaw, Yaw(opened))) * OpenAngle;
                // Shut, the leaf lies within the wall; open, it clears the jamb.
                float inward = -Vector3.Dot(Quaternion.Euler(0, _shutYaw, 0) * Vector3.forward, opened);
                _shut = _slid = new Vector3(_leafWidth / 2, 0, inward * 2.6f) / 100;
            }
            Pose();
            enabled = true;
        }

        /// <summary>The turn that points local x along a direction on the floor.</summary>
        static float Yaw(Vector3 way) => Mathf.Atan2(-way.z, way.x) * Mathf.Rad2Deg;

        void Update()
        {
            float goal = _open ? 1 : 0;
            _at = Mathf.MoveTowards(_at, goal, Time.deltaTime / Seconds);
            Pose();
            // Only a shut door stops the walker, and never one standing in it.
            bool shut = _at <= 0;
            if (_at != goal || shut && Blocked()) return;
            _collider.isTrigger = !shut;
            enabled = false;
        }

        bool Blocked()
        {
            var half = _collider.size / 2 + new Vector3(0, 0, 0.05f);
            return Physics.CheckBox(_leaf.TransformPoint(_collider.center), half, _leaf.rotation, 1 << WalkerLayer);
        }

        void Pose()
        {
            float t = Mathf.SmoothStep(0, 1, _at);
            transform.SetLocalPositionAndRotation(_hinge, Quaternion.Euler(0, _shutYaw + _turn * t, 0));
            _leaf.localPosition = Vector3.Lerp(_shut, _slid, t);
            _collider.isTrigger = true;
        }

        /// <summary>Hides what is above a height, to look in from above.</summary>
        public void SetCut(float height)
        {
            foreach (var (part, data) in _parts)
            {
                float h = Mathf.Min(data.h, height - data.z);
                part.gameObject.SetActive(h > 0);
                if (h > 0) ApartmentView.Place(part, data, h);
            }
            float top = Mathf.Min(_leafHeight, height) / 100;
            _collider.center = new Vector3(0, top / 2, 0);
            _collider.size = new Vector3(_leafWidth / 100, top, 0.05f);
            enabled = true;
        }
    }
}
