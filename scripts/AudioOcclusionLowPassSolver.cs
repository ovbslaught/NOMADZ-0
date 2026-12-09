using Godot;
using System;

/// <summary>
/// Low-pass filter solver for audio occlusion based on line-of-sight and material absorption.
/// Applies dynamic AudioEffectLowPassFilter cutoff based on occlusion factor.
/// </summary>
public partial class AudioOcclusionLowPassSolver : Node3D
{
    [Export] public float MaxCutoffHz { get; set; } = 22000f;
    [Export] public float MinCutoffHz { get; set; } = 200f;
    [Export] public float OcclusionRayLength { get; set; } = 32f;
    [Export] public float UpdateInterval { get; set; } = 0.05f;

    private AudioStreamPlayer3D _player;
    private AudioEffectLowPassFilter _lpf;
    private float _timer;
    private PhysicsRayQueryParameters3D _rayParams;

    public override void _Ready()
    {
        _player = GetNodeOrNull<AudioStreamPlayer3D>("AudioStreamPlayer3D");
        if (_player == null)
        {
            GD.PushWarning("AudioOcclusionLowPassSolver: no AudioStreamPlayer3D child");
            return;
        }

        var bus = AudioServer.GetBusIndex(_player.Bus);
        if (bus < 0) return;

        var effectCount = AudioServer.GetBusEffectCount(bus);
        for (int i = 0; i < effectCount; i++)
        {
            var effect = AudioServer.GetBusEffect(bus, i);
            if (effect is AudioEffectLowPassFilter lpf)
            {
                _lpf = lpf;
                break;
            }
        }

        if (_lpf == null)
        {
            _lpf = new AudioEffectLowPassFilter();
            AudioServer.AddBusEffect(bus, _lpf);
        }

        _rayParams = new PhysicsRayQueryParameters3D();
    }

    public override void _Process(double delta)
    {
        _timer += (float)delta;
        if (_timer < UpdateInterval || _player == null || _lpf == null)
            return;
        _timer = 0f;

        var listener = GetViewport().GetCamera3D();
        if (listener == null) return;

        var from = _player.GlobalPosition;
        var to = listener.GlobalPosition;
        var occlusion = ComputeOcclusion(from, to);
        _lpf.CutoffHz = Mathf.Lerp(MinCutoffHz, MaxCutoffHz, 1f - occlusion);
    }

    private float ComputeOcclusion(Vector3 from, Vector3 to)
    {
        var space = GetWorld3D().DirectSpaceState;
        _rayParams.From = from;
        _rayParams.To = to;
        _rayParams.CollisionMask = 1; // world geometry
        var result = space.IntersectRay(_rayParams);
        if (result.Count == 0)
            return 0f;

        var hitDist = from.DistanceTo((Vector3)result["position"]);
        var totalDist = from.DistanceTo(to);
        return Mathf.Clamp(hitDist / totalDist, 0f, 1f);
    }
}
