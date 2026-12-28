using System;
using System.Collections.Generic;
using UnityEngine;

namespace OdaWSala
{
    /// <summary>
    /// Touch input and camera. Looking in from above: one finger orbits or moves
    /// the selected piece, two fingers pan and zoom. Walking: one finger looks
    /// around and Flutter's joystick moves.
    /// </summary>
    public class CameraRig : MonoBehaviour
    {
        enum Gesture { None, Pending, Look, MoveItem, Pinch }

        const int Touchable = Physics.DefaultRaycastLayers & ~(1 << ApartmentView.BarrierLayer);
        const float EyeHeight = 1.6f, WalkSpeed = 1.7f, DoorReach = 1.6f;

        /// <summary>A piece's id, or none, and the place on it, the floor or a wall.</summary>
        public Action<string, Vector3?> Tapped;

        /// <summary>Where the walker stands and the spot they look at.</summary>
        public Action<Vector3, Vector3> Walked;
        public Action<string, Vector3> ItemDragged;
        public Action ItemPicked;
        public Action ItemDropped;
        public Action<string> DoorTapped;
        public Action<string> NearDoor;
        public Func<string> SelectedId;
        public Func<ICollection<DoorView>> Doors;

        Camera _camera;
        CharacterController _body;
        bool _walking;
        Vector2 _stick;

        Vector3 _target;
        float _yaw = 20, _pitch = 58, _distance = 14;
        float _walkYaw, _walkPitch;
        Spawn _spawn;
        Vector3 _toldAt;
        float _toldYaw, _nextTell;

        Gesture _gesture;
        Vector2 _start, _last;
        Vector3? _touched;
        FurnitureView _pressed;
        DoorView _pressedDoor;
        string _near = "";
        Plane _dragPlane;
        Vector3 _grab;
        float _pinch;
        Vector2 _pinchCentre;

        void Awake()
        {
            var go = new GameObject("Camera") { tag = "MainCamera" };
            go.transform.SetParent(transform, false);
            _camera = go.AddComponent<Camera>();
            _camera.nearClipPlane = 0.05f;
            _camera.farClipPlane = 80;
            _camera.clearFlags = CameraClearFlags.SolidColor;
            _camera.backgroundColor = new Color(0.89f, 0.92f, 0.91f);

            var body = new GameObject("Walker") { layer = 2 }; // Ignore Raycast
            body.transform.SetParent(transform, false);
            _body = body.AddComponent<CharacterController>();
            _body.radius = 0.2f;
            _body.height = 1.7f;
            _body.center = new Vector3(0, 0.88f, 0);
            _body.stepOffset = 0.1f;
            _body.enabled = false;
        }

        public void Frame(Bounds flat, Spawn spawn)
        {
            _target = new Vector3(flat.center.x, 0, flat.center.z);
            _distance = Mathf.Max(flat.size.x, flat.size.z) * 1.35f;
            _yaw = 20;
            _pitch = 58;
            _spawn = spawn;
            StandAtEntrance();
        }

        void StandAtEntrance()
        {
            if (_spawn == null) return;
            _body.enabled = false;
            _body.transform.position = ApartmentView.ToWorld(_spawn.x, _spawn.y, 5);
            _body.enabled = _walking;
            _walkYaw = _spawn.yaw;
            _walkPitch = 5;
            _nextTell = 0;
            _toldAt = Vector3.positiveInfinity;
        }

        public void SetWalking(bool walking)
        {
            CancelGesture();
            bool starting = walking && !_walking;
            _walking = walking;
            _stick = Vector2.zero;
            _body.enabled = walking;
            if (starting) StandAtEntrance();
            _camera.fieldOfView = walking ? 68 : 42;
            if (!walking) SetNear("");
        }

        public void SetStick(float right, float forward) => _stick = new Vector2(right, forward);

        void OnApplicationPause(bool paused)
        {
            _stick = Vector2.zero;
            if (paused) CancelGesture();
        }

        void LateUpdate()
        {
            ReadInput();
            var t = _camera.transform;
            if (_walking)
            {
                // Barriers close every way out; this is for whatever slips past them.
                if (_body.transform.position.y < -0.5f) StandAtEntrance();
                SetNear(DoorAhead());
                TellWhere();
                var turn = Quaternion.Euler(0, _walkYaw, 0);
                _body.SimpleMove(turn * new Vector3(_stick.x, 0, _stick.y) * WalkSpeed);
                t.SetPositionAndRotation(
                    _body.transform.position + Vector3.up * EyeHeight,
                    Quaternion.Euler(_walkPitch, _walkYaw, 0));
            }
            else
            {
                var look = Quaternion.Euler(_pitch, _yaw, 0);
                // Step back on narrow screens so the flat still fits across.
                float fit = Mathf.Clamp(1 / Mathf.Max(_camera.aspect, 0.01f), 1, 2);
                t.SetPositionAndRotation(_target - look * Vector3.forward * (_distance * fit), look);
            }
        }

        /// <summary>The door within reach that is closest, favouring the one looked at.</summary>
        string DoorAhead()
        {
            string id = "";
            float best = float.MaxValue;
            var ahead = Quaternion.Euler(0, _walkYaw, 0) * Vector3.forward;
            foreach (var door in Doors())
            {
                var way = door.Doorway - _body.transform.position;
                way.y = 0;
                // A little further before letting go, so the button does not flicker.
                if (way.magnitude > (door.Id == _near ? DoorReach + 0.2f : DoorReach)) continue;
                float score = way.magnitude - 0.8f * Vector3.Dot(way.normalized, ahead);
                if (score >= best) continue;
                best = score;
                id = door.Id;
            }
            return id;
        }

        void TellWhere()
        {
            var at = _body.transform.position;
            bool moved = !((at - _toldAt).sqrMagnitude < 0.04f) || Mathf.Abs(Mathf.DeltaAngle(_walkYaw, _toldYaw)) > 10;
            if (!moved || Time.unscaledTime < _nextTell) return;
            _toldAt = at;
            _toldYaw = _walkYaw;
            _nextTell = Time.unscaledTime + 0.15f;
            // Up to two metres ahead, or as far as the wall in between.
            var ahead = Quaternion.Euler(0, _walkYaw, 0) * Vector3.forward;
            float reach = Physics.Raycast(at + Vector3.up * EyeHeight, ahead, out var hit, 2, Touchable,
                QueryTriggerInteraction.Ignore) ? Mathf.Max(0, hit.distance - 0.1f) : 2;
            Walked(at, at + ahead * reach);
        }

        void SetNear(string id)
        {
            if (id == _near) return;
            _near = id;
            NearDoor(id);
        }

        void ReadInput()
        {
            if (Input.touchCount >= 2)
            {
                var a = Input.GetTouch(0).position;
                var b = Input.GetTouch(1).position;
                float gap = Vector2.Distance(a, b);
                var centre = (a + b) / 2;
                if (_gesture != Gesture.Pinch)
                {
                    CancelGesture();
                    _gesture = Gesture.Pinch;
                }
                else if (!_walking)
                {
                    Zoom(_pinch / Mathf.Max(gap, 1));
                    Pan(centre - _pinchCentre);
                }
                _pinch = gap;
                _pinchCentre = centre;
                return;
            }
            if (_gesture == Gesture.Pinch)
            {
                // Wait for every finger to lift before starting something new.
                if (Input.touchCount == 0) _gesture = Gesture.None;
                return;
            }

            bool down, held, up;
            Vector2 at;
            if (Input.touchCount == 1)
            {
                var touch = Input.GetTouch(0);
                at = touch.position;
                down = touch.phase == TouchPhase.Began;
                up = touch.phase == TouchPhase.Ended;
                held = touch.phase == TouchPhase.Moved || touch.phase == TouchPhase.Stationary;
                if (touch.phase == TouchPhase.Canceled)
                {
                    CancelGesture();
                    return;
                }
            }
            else if (Application.isEditor)
            {
                at = Input.mousePosition;
                down = Input.GetMouseButtonDown(0);
                up = Input.GetMouseButtonUp(0);
                held = Input.GetMouseButton(0);
                if (!_walking && Input.mouseScrollDelta.y != 0) Zoom(1 - Input.mouseScrollDelta.y * 0.08f);
            }
            else
            {
                CancelGesture();
                return;
            }

            if (down) Press(at);
            else if (up) Release();
            else if (held && _gesture != Gesture.None) Drag(at);
        }

        void Press(Vector2 at)
        {
            _start = _last = at;
            _gesture = Gesture.Pending;
            _pressed = null;
            _pressedDoor = null;
            _touched = null;
            if (!Physics.Raycast(_camera.ScreenPointToRay(at), out var hit, 100, Touchable,
                    QueryTriggerInteraction.Collide)) return;
            // A little off the surface, so a tapped wall counts as its room.
            _touched = hit.point + hit.normal * 0.05f;
            _pressed = hit.collider.GetComponent<FurnitureView>();
            _pressedDoor = hit.collider.GetComponentInParent<DoorView>();
            if (_pressed == null) return;
            _dragPlane = new Plane(Vector3.up, hit.point);
            _grab = hit.point - _pressed.transform.position;
        }

        void Drag(Vector2 at)
        {
            if (_gesture == Gesture.Pending)
            {
                float slop = Mathf.Max(8, Screen.dpi * 0.06f);
                if (Vector2.Distance(at, _start) < slop) return;
                bool moves = !_walking && _pressed != null && _pressed.Id == SelectedId();
                _gesture = moves ? Gesture.MoveItem : Gesture.Look;
                _last = at;
                if (moves) ItemPicked();
            }
            var delta = (at - _last) / Mathf.Max(Screen.height, 1);
            if (_gesture == Gesture.MoveItem)
            {
                var ray = _camera.ScreenPointToRay(at);
                if (at != _last && _dragPlane.Raycast(ray, out float distance))
                    ItemDragged(_pressed.Id, ray.GetPoint(distance) - _grab);
            }
            else if (_walking)
            {
                _walkYaw -= delta.x * 110;
                _walkPitch = Mathf.Clamp(_walkPitch + delta.y * 90, -60, 60);
            }
            else
            {
                _yaw += delta.x * 220;
                _pitch = Mathf.Clamp(_pitch - delta.y * 140, 15, 89);
            }
            _last = at;
        }

        void Release()
        {
            if (_gesture == Gesture.Pending && _pressedDoor != null) DoorTapped(_pressedDoor.Id);
            else if (_gesture == Gesture.Pending) Tapped(_pressed == null ? "" : _pressed.Id, _touched);
            CancelGesture();
        }

        void CancelGesture()
        {
            bool moving = _gesture == Gesture.MoveItem;
            _gesture = Gesture.None;
            _pressed = null;
            if (moving) ItemDropped();
        }

        void Zoom(float factor) => _distance = Mathf.Clamp(_distance * factor, 2.5f, 30);

        void Pan(Vector2 pixels)
        {
            float metres = 2 * _distance * Mathf.Tan(_camera.fieldOfView / 2 * Mathf.Deg2Rad) / Mathf.Max(Screen.height, 1);
            var move = Quaternion.Euler(0, _yaw, 0) * new Vector3(-pixels.x, 0, -pixels.y) * metres;
            _target += move;
        }
    }
}
