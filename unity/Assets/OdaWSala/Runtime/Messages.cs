using System;

namespace OdaWSala
{
    // Field names are the JSON protocol shared with app/lib/src/unity/unity_link.dart.
    // Lengths are centimetres in plan axes: x right, y up the page, z height.

    [Serializable]
    public class Message
    {
        public string type;
        public SceneData scene;
        public RoomColor[] rooms;
        public string id;
        public float x, y, z;
        public int turns;
        public bool ok;
        public bool rug;
        public PartData[] parts;
        public string mode;
    }

    [Serializable]
    public class SceneData
    {
        public float ceiling;
        public Spawn spawn;
        public BoxData[] solids, paints, floors, openings, doorZones;
    }

    [Serializable]
    public class Spawn
    {
        public float x, y, yaw;
    }

    [Serializable]
    public class BoxData
    {
        public string room, kind;
        public bool alongY, sliding;
        public float x, y, z, w, d, h;
    }

    [Serializable]
    public class RoomColor
    {
        public string room, color;
    }

    [Serializable]
    public class PartData
    {
        public string kind, finish, color;
        public float x, y, z, w, d, h, bevel;
    }

    [Serializable]
    public class Reply
    {
        public string type, id;
        public float x, y;
    }
}
