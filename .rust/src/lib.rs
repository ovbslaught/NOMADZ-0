use godot::prelude::*;

struct MyExtension;

#[gdextension]
unsafe impl ExtensionLibrary for MyExtension {}

#[derive(GodotClass)]
#[class(base=Node)]
struct SolRender {
    base: Base<Node>,
}

#[godot_api]
impl INode for SolRender {
    fn init(base: Base<Node>) -> Self {
        Self { base }
    }
}

#[godot_api]
impl SolRender {
    #[func]
    fn get_sol_tint(&self) -> Color {
        let t = Time::singleton().get_ticks_msec() as f32 * 0.001;
        Color::from_hsv(t.fract() * 0.1 + 0.55, 0.6, 0.85, 1.0)
    }

    #[func]
    fn apply_to_mesh(&mut self, mesh_instance: Gd<MeshInstance3D>) {
        if let Some(mat) = mesh_instance.get_surface_override_material(0) {
            if let Ok(mut std_mat) = mat.try_cast::<StandardMaterial3D>() {
                std_mat.set_albedo(self.get_sol_tint());
            }
        }
    }
}
