//! The controls every page uses. Each one draws itself, so it looks the same on every system.
use eframe::egui::*;

use super::colors::*;
use super::fonts;

pub fn heading(ui: &mut Ui, text: &str) {
    ui.label(RichText::new(text).font(fonts::bold(12.0)).color(FOCUS));
}

/// A line that takes no room while it has nothing to say.
pub fn status(ui: &mut Ui, text: &str) {
    if !text.is_empty() {
        ui.add_space(8.0);
        ui.label(RichText::new(text).color(TEXT_SECONDARY));
    }
}

fn focus_border(ui: &Ui, response: &Response) {
    if response.has_focus() {
        let stroke = Stroke::new(2.0, FOCUS);
        ui.painter()
            .rect_stroke(response.rect, 0, stroke, StrokeKind::Outside);
    }
    // The Tab key can reach a control that is scrolled out of view.
    if response.gained_focus() {
        ui.scroll_to_rect(response.rect.expand(4.0), None);
    }
}

fn text(ui: &Ui, text: &str, font: FontId, color: Color32) -> std::sync::Arc<Galley> {
    ui.painter().layout_no_wrap(text.into(), font, color)
}

fn paint_centered(ui: &Ui, area: Rect, galley: std::sync::Arc<Galley>) {
    let place = area.center() - galley.size() / 2.0;
    ui.painter().galley(place, galley, TEXT);
}

/// The tab strip, across the whole width.
pub fn tabs(ui: &mut Ui, names: &[&str], selected: &mut usize) {
    let (strip, _) = ui.allocate_exact_size(vec2(ui.available_width(), 32.0), Sense::hover());
    let width = strip.width() / names.len() as f32;
    let tab = |place: f32| {
        Rect::from_min_size(
            strip.min + vec2(place * width, 0.0),
            vec2(width, strip.height()),
        )
    };
    let responses: Vec<_> = (0..names.len())
        .map(|index| {
            ui.interact(
                tab(index as f32),
                ui.scope_id().with(("tab", index)),
                Sense::click(),
            )
        })
        .collect();
    if let Some(clicked) = responses.iter().position(Response::clicked) {
        *selected = clicked;
    }

    let painter = ui.painter();
    painter.rect_filled(strip, 3, CONTROL);
    for index in 1..names.len() {
        let line = strip.shrink2(vec2(0.0, 4.0)).y_range();
        painter.vline(
            tab(index as f32).left(),
            line,
            Stroke::new(1.0, BORDER_SUBTLE),
        );
    }
    let place =
        ui.ctx()
            .animate_value_with_time(ui.scope_id().with("tabs"), *selected as f32, 0.18);
    let border = Stroke::new(1.0, ACCENT_BORDER);
    painter.rect(tab(place), 3, ACCENT_STRONG, border, StrokeKind::Inside);

    for (index, response) in responses.iter().enumerate() {
        let chosen = index == *selected;
        let color = if chosen { TEXT } else { TEXT_TERTIARY };
        let label = text(ui, names[index], fonts::code_bold(13.5), color);
        // This font sits a little high.
        paint_centered(ui, response.rect.translate(vec2(0.0, 1.0)), label);
        focus_border(ui, response);
        response.widget_info(|| WidgetInfo::selected(Role::Tab, true, chosen, names[index]));
    }
}

pub fn push(ui: &mut Ui, label: &str, accent: bool) -> bool {
    let galley = text(ui, label, fonts::normal(12.0), TEXT);
    let size = vec2((galley.size().x + 24.0).max(92.0), 28.0);
    let (rect, response) = ui.allocate_exact_size(size, Sense::click());
    let (hovered, down) = (response.hovered(), response.is_pointer_button_down_on());
    let (fill, border) = match (accent, hovered, down) {
        (true, true, false) => (ACCENT_HOVER, ACCENT),
        (true, ..) => (ACCENT, ACCENT),
        (false, _, true) => (PRESSED, BORDER_STRONG),
        (false, true, _) => (HOVER, BORDER_STRONG),
        _ => (CONTROL, BORDER_STRONG),
    };
    ui.painter()
        .rect(rect, 1, fill, Stroke::new(1.0, border), StrokeKind::Inside);
    paint_centered(ui, rect, galley);
    focus_border(ui, &response);
    response.widget_info(|| WidgetInfo::labeled(Role::Button, ui.is_enabled(), label));
    response.clicked()
}

/// Returns true when it was changed.
pub fn check(ui: &mut Ui, label: &str, checked: &mut bool) -> bool {
    let galley = text(ui, label, fonts::normal(12.0), TEXT);
    // A little room at the end keeps the focus border off the text.
    let size = vec2(30.0 + galley.size().x, 28.0);
    let (rect, mut response) = ui.allocate_exact_size(size, Sense::click());
    if response.clicked() {
        *checked = !*checked;
        response.mark_changed();
    }
    let square = Rect::from_center_size(rect.left_center() + vec2(9.0, 0.0), Vec2::splat(18.0));
    let (fill, border) = match (*checked, response.hovered()) {
        (true, _) => (ACCENT, ACCENT_BORDER),
        (false, true) => (HOVER, BORDER_STRONG),
        (false, false) => (CONTROL, BORDER_STRONG),
    };
    let painter = ui.painter();
    painter.rect(
        square,
        1,
        fill,
        Stroke::new(1.0, border),
        StrokeKind::Inside,
    );
    if *checked {
        let mark = [(-5.0, 0.0), (-1.5, 3.5), (5.0, -4.0)];
        let mark = mark.map(|(x, y)| square.center() + vec2(x, y));
        painter.line(mark.into(), Stroke::new(2.0, TEXT));
    }
    let place = pos2(rect.left() + 26.0, rect.center().y - galley.size().y / 2.0);
    painter.galley(place, galley, TEXT);
    focus_border(ui, &response);
    response.widget_info(|| WidgetInfo::selected(Role::CheckBox, true, *checked, label));
    response.changed()
}

pub fn link(ui: &mut Ui, label: &str, font: FontId) -> bool {
    let wrap = ui.available_width();
    let galley = ui.painter().layout(label.into(), font, TEXT, wrap);
    let (rect, response) = ui.allocate_exact_size(galley.size(), Sense::click());
    ui.painter().galley(rect.min, galley, TEXT);
    if response.hovered() {
        let line = Stroke::new(1.0, TEXT);
        ui.painter()
            .hline(rect.x_range(), rect.bottom() - 0.5, line);
    }
    focus_border(ui, &response);
    response.widget_info(|| WidgetInfo::labeled(Role::Link, true, label));
    response.on_hover_cursor(CursorIcon::PointingHand).clicked()
}

/// A name, a folder that wraps when it is long, and a button to open it. Returns true when that was pressed.
pub fn folder_row(ui: &mut Ui, name: &str, folder: &str) -> bool {
    let width = ui.available_width();
    let wrap = (width - 60.0 - 34.0).max(40.0);
    let font = fonts::normal(12.0);
    let path = ui
        .painter()
        .layout(folder.into(), font, TEXT_SECONDARY, wrap);
    let height = path.size().y.max(26.0);
    let (row, response) = ui.allocate_exact_size(vec2(width, height), Sense::hover());
    response.widget_info(|| WidgetInfo::labeled(Role::Label, true, format!("{name}: {folder}")));

    let label = text(ui, &format!("{name}:"), fonts::bold(12.0), TEXT);
    let top = row.center().y - path.size().y / 2.0;
    let line = path.size().y / path.rows.len().max(1) as f32;
    let label_top = top + (line - label.size().y) / 2.0;
    ui.painter()
        .galley(pos2(row.left(), label_top), label, TEXT);
    ui.painter()
        .galley(pos2(row.left() + 60.0, top), path, TEXT);

    let button = Rect::from_center_size(row.right_center() - vec2(13.0, 0.0), Vec2::splat(26.0));
    let response = ui.interact(button, ui.scope_id().with(name), Sense::click());
    let fill = match (response.is_pointer_button_down_on(), response.hovered()) {
        (true, _) => PRESSED,
        (_, true) => HOVER,
        _ => Color32::TRANSPARENT,
    };
    // A drawing of a folder
    let painter = ui.painter();
    painter.rect_filled(button, 3, fill);
    let folder = Rect::from_center_size(button.center(), vec2(16.0, 12.0));
    let tab = Rect::from_min_size(folder.min - vec2(0.0, 1.0), vec2(7.0, 4.0));
    painter.rect_filled(tab, 1, TEXT_SECONDARY);
    painter.rect_filled(folder.with_min_y(folder.top() + 1.0), 1, TEXT_SECONDARY);
    focus_border(ui, &response);
    let label = format!("Open {} location", name.to_lowercase());
    response.widget_info(|| WidgetInfo::labeled(Role::Button, true, &label));
    response.on_hover_cursor(CursorIcon::PointingHand).clicked()
}
