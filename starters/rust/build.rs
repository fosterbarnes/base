fn main() {
    slint_build::compile("ui/main.slint").unwrap();
    embed_resource::compile("resources.rc", embed_resource::NONE)
        .manifest_optional()
        .unwrap();
}
