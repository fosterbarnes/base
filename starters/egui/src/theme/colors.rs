//! The colors from the theming guide.
use eframe::egui::{Color32, Context, CornerRadius, Stroke, Theme, Visuals};

pub const APP_BACKGROUND: Color32 = Color32::from_rgb(0x1b, 0x1b, 0x1b);
pub const SURFACE_LOWERED: Color32 = Color32::from_rgb(0x22, 0x22, 0x22);
pub const CONTROL: Color32 = Color32::from_rgb(0x2a, 0x2a, 0x2a);
pub const HOVER: Color32 = Color32::from_rgb(0x40, 0x40, 0x40);
pub const PRESSED: Color32 = Color32::from_rgb(0x38, 0x38, 0x38);
pub const ACCENT_STRONG: Color32 = Color32::from_rgb(0x52, 0x3e, 0x6e);
pub const ACCENT: Color32 = Color32::from_rgb(0x76, 0x5e, 0x98);
pub const ACCENT_HOVER: Color32 = Color32::from_rgb(0x93, 0x73, 0xc0);
pub const ACCENT_BORDER: Color32 = Color32::from_rgb(0x83, 0x63, 0xb0);
pub const BORDER_SUBTLE: Color32 = Color32::from_rgb(0x3f, 0x3f, 0x3f);
pub const BORDER_STRONG: Color32 = Color32::from_rgb(0x5e, 0x5e, 0x5e);
pub const TEXT: Color32 = Color32::from_rgb(0xff, 0xff, 0xff);
pub const TEXT_SECONDARY: Color32 = Color32::from_rgb(0xd0, 0xd0, 0xd0);
pub const TEXT_TERTIARY: Color32 = Color32::from_rgb(0xcc, 0xcc, 0xcc);
pub const FOCUS: Color32 = Color32::from_rgb(0xac, 0x98, 0xc7);

/// The same colors for egui's own controls, such as text boxes and scroll bars.
pub fn apply(ctx: &Context) {
    let mut visuals = Visuals::dark();
    visuals.override_text_color = Some(TEXT);
    visuals.panel_fill = APP_BACKGROUND;
    visuals.window_fill = SURFACE_LOWERED;
    visuals.window_stroke = Stroke::new(1.0, BORDER_SUBTLE);
    visuals.window_corner_radius = CornerRadius::same(4);
    visuals.extreme_bg_color = APP_BACKGROUND;
    visuals.selection.bg_fill = ACCENT_STRONG;
    visuals.selection.stroke = Stroke::new(1.0, FOCUS);
    visuals.hyperlink_color = ACCENT_HOVER;
    let widgets = &mut visuals.widgets;
    for (look, fill, border) in [
        (&mut widgets.inactive, CONTROL, BORDER_STRONG),
        (&mut widgets.hovered, HOVER, BORDER_STRONG),
        (&mut widgets.active, PRESSED, ACCENT_BORDER),
        (&mut widgets.open, PRESSED, BORDER_STRONG),
    ] {
        look.bg_fill = fill;
        look.weak_bg_fill = fill;
        look.bg_stroke = Stroke::new(1.0, border);
        look.corner_radius = CornerRadius::same(1);
        look.expansion = 0.0;
    }
    ctx.set_theme(Theme::Dark);
    ctx.set_visuals_of(Theme::Dark, visuals);
}
