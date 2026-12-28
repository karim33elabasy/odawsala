using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace OdaWSala
{
    /// <summary>
    /// The only object Flutter talks to: sendToUnity("FlatBridge", "Receive", json).
    /// Unity keeps no design state of its own; Flutter's answer is always final.
    /// </summary>
    public class FlatBridge : MonoBehaviour
    {
        readonly Dictionary<string, FurnitureView> _items = new Dictionary<string, FurnitureView>();
        ApartmentView _flat;
        CameraRig _camera;
        string _selected = "";
        bool _walking;
        float _wall = 120;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void Boot() => new GameObject("FlatBridge").AddComponent<FlatBridge>();

        void Awake()
        {
            DontDestroyOnLoad(gameObject);
            Application.targetFrameRate = 60;

            var sun = new GameObject("Sun").AddComponent<Light>();
            sun.transform.SetParent(transform, false);
            sun.transform.rotation = Quaternion.Euler(62, -35, 0);
            sun.type = LightType.Directional;
            sun.color = new Color(1f, 0.96f, 0.9f);
            sun.intensity = 1.1f;
            sun.shadows = LightShadows.Soft;
            sun.shadowStrength = 0.55f;
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.62f, 0.64f, 0.66f);
            RenderSettings.ambientEquatorColor = new Color(0.52f, 0.51f, 0.5f);
            RenderSettings.ambientGroundColor = new Color(0.4f, 0.38f, 0.36f);

            RenderSettings.defaultReflectionMode = DefaultReflectionMode.Custom;
            RenderSettings.customReflectionTexture = Materials.Surroundings();
            RenderSettings.reflectionIntensity = 0.5f; // Only metal reflects; see Materials.

            _flat = new GameObject("Flat").AddComponent<ApartmentView>();
            _flat.transform.SetParent(transform, false);
            _camera = new GameObject("CameraRig").AddComponent<CameraRig>();
            _camera.transform.SetParent(transform, false);
            _camera.SelectedId = () => _selected;
            _camera.Tapped = (id, at) => Send(new Reply
            {
                type = "tap", id = id, hit = at.HasValue,
                x = (at?.x ?? 0) * 100, y = (at?.z ?? 0) * 100,
            });
            _camera.Walked = (at, look) => Send(new Reply
            {
                type = "at", x = at.x * 100, y = at.z * 100, lookX = look.x * 100, lookY = look.z * 100,
            });
            _camera.Doors = () => _flat.Doors;
            _camera.DoorTapped = id => Send(new Reply { type = "door", id = id });
            _camera.NearDoor = id => Send(new Reply { type = "near", id = id });
            _camera.ItemDragged = (id, p) => Send(new Reply { type = "drag", id = id, x = p.x * 100, y = p.z * 100 });
            _camera.ItemPicked = () => _flat.ShowDoorZones(true);
            _camera.ItemDropped = () =>
            {
                _flat.ShowDoorZones(false);
                Send(new Reply { type = "drop" });
            };
        }

        void Start() => Send(new Reply { type = "ready" });

        static void Send(Reply reply) => SendToFlutter.Send(JsonUtility.ToJson(reply));

        // Called from Flutter.
        public void Receive(string json)
        {
            var m = JsonUtility.FromJson<Message>(json);
            switch (m.type)
            {
                case "ping":
                    Send(new Reply { type = "ready" });
                    break;
                case "load":
                    foreach (var item in _items.Values) Destroy(item.gameObject);
                    _items.Clear();
                    _selected = "";
                    _flat.Build(m.scene);
                    _camera.Frame(_flat.Bounds, m.scene.spawn);
                    break;
                case "put":
                    if (!_items.TryGetValue(m.id, out var view))
                    {
                        view = new GameObject(m.id).AddComponent<FurnitureView>();
                        view.transform.SetParent(transform, false);
                        _items[m.id] = view;
                    }
                    view.Build(m);
                    view.Pose(m);
                    view.SetSelected(m.id == _selected);
                    break;
                case "move":
                    if (_items.TryGetValue(m.id, out var moved)) moved.Pose(m);
                    break;
                case "remove":
                    if (_items.Remove(m.id, out var gone)) Destroy(gone.gameObject);
                    break;
                case "select":
                    if (_items.TryGetValue(_selected, out var before)) before.SetSelected(false);
                    _selected = m.id;
                    if (_items.TryGetValue(_selected, out var now)) now.SetSelected(true);
                    break;
                case "paint":
                    _flat.Paint(m.rooms);
                    break;
                case "floor":
                    _flat.Lay(m.rooms);
                    break;
                case "doors":
                    _flat.SetDoors(m.doors);
                    break;
                case "camera":
                    _walking = m.mode == "walk";
                    _flat.SetCutaway(!_walking, _wall);
                    _camera.SetWalking(_walking);
                    break;
                case "walls":
                    _wall = m.h;
                    if (!_walking) _flat.SetCutaway(true, _wall);
                    break;
                case "walk":
                    _camera.SetStick(m.x, m.y);
                    break;
                default:
                    Debug.LogWarning($"Unknown message from Flutter: {m.type}");
                    break;
            }
        }
    }
}
