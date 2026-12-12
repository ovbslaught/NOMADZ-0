using Godot;
using System;

/// HUD static noise sampler for ECM jam interference overlay.
public partial class HudStaticNoiseSampler : Control
{
    [Export] public float NoiseIntensity { get; set; } = 0.35f;
    [Export] public float JamInfluence { get; set; } = 0.0f;

    private float _time;

    public override void _Process(double delta)
    {
        _time += (float)delta;
        QueueRedraw();
    }

    public override void _Draw()
    {
        if (JamInfluence < 0.01f) return;
        var noise = new FastNoiseLite();
        noise.Seed = (int)(_time * 100);
        noise.Frequency = 8.0f;
        var size = GetRect().Size;
        for (int x = 0; x < size.X; x += 4)
        {
            for (int y = 0; y < size.Y; y += 4)
            {
                float n = noise.GetNoise2D(x + _time * 20, y);
                if (Mathf.Abs(n) * JamInfluence > 0.4f)
                {
                    DrawRect(new Rect2(x, y, 4, 4), new Color(1, 1, 1, NoiseIntensity * JamInfluence));
                }
            }
        }
    }

    public void SetJamInfluence(float influence)
    {
        JamInfluence = Mathf.Clamp(influence, 0f, 1f);
    }
}
