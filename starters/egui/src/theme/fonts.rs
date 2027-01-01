//! Uses the fonts of the system. egui's own fonts fill in for the ones it doesn't have.
use std::sync::Arc;

use eframe::egui::{Context, FontData, FontDefinitions, FontFamily, FontId, TextStyle};

const NORMAL: &[&str] = &[
    "C:/Windows/Fonts/segoeui.ttf",
    "/System/Library/Fonts/SFNS.ttf",
    "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
];
const BOLD: &[&str] = &[
    "C:/Windows/Fonts/seguisb.ttf",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
];
const CODE: &[&str] = &[
    "C:/Windows/Fonts/consola.ttf",
    "/System/Library/Fonts/SFNSMono.ttf",
];
const CODE_BOLD: &[&str] = &[
    "C:/Windows/Fonts/consolab.ttf",
    "/System/Library/Fonts/SFNSMono.ttf",
];

pub fn normal(size: f32) -> FontId {
    FontId::proportional(size)
}

pub fn bold(size: f32) -> FontId {
    FontId::new(size, FontFamily::Name("bold".into()))
}

pub fn code(size: f32) -> FontId {
    FontId::monospace(size)
}

pub fn code_bold(size: f32) -> FontId {
    FontId::new(size, FontFamily::Name("codeBold".into()))
}

pub fn apply(ctx: &Context) {
    let mut fonts = FontDefinitions::default();
    let normal_fallback = fonts.families[&FontFamily::Proportional].clone();
    let code_fallback = fonts.families[&FontFamily::Monospace].clone();
    for (family, files, fallback) in [
        (FontFamily::Proportional, NORMAL, &normal_fallback),
        (FontFamily::Name("bold".into()), BOLD, &normal_fallback),
        (FontFamily::Monospace, CODE, &code_fallback),
        (
            FontFamily::Name("codeBold".into()),
            CODE_BOLD,
            &code_fallback,
        ),
    ] {
        let mut names = fallback.clone();
        if let Some(font) = files.iter().find_map(|file| std::fs::read(file).ok()) {
            let name = format!("{family}");
            fonts
                .font_data
                .insert(name.clone(), Arc::new(FontData::from_owned(font)));
            names.insert(0, name);
        }
        fonts.families.insert(family, names);
    }
    ctx.set_fonts(fonts);
    ctx.all_styles_mut(|style| {
        for (text, font) in [
            (TextStyle::Body, normal(12.0)),
            (TextStyle::Button, normal(12.0)),
            (TextStyle::Small, normal(11.0)),
            (TextStyle::Heading, bold(22.0)),
            (TextStyle::Monospace, code(12.0)),
        ] {
            style.text_styles.insert(text, font);
        }
    });
}
