use anyhow::{Result, anyhow};
use krilla::Document;
use krilla::action::{Action, LinkAction};
use krilla::annotation::{Annotation, LinkAnnotation, Target};
use krilla::color::rgb;
use krilla::destination::{Destination, XyzDestination};
use krilla::geom::{PathBuilder, Point, Rect, Size, Transform};
use krilla::num::NormalizedF32;
use krilla::outline::{Outline, OutlineNode};
use krilla::page::PageSettings;
use krilla::paint::{Fill, FillRule, LineCap, LineJoin, Stroke, StrokeDash};

use crate::pdf::FontPack;
use crate::pdf::layout::{DrawOp, LinkTarget, OutlineEntry, RenderedPlan};

pub(crate) fn render_pdf(
    plan: RenderedPlan,
    fonts: &mut FontPack,
    cancelled: &dyn Fn() -> bool,
) -> Result<Vec<u8>> {
    let mut doc = Document::new();
    let settings =
        PageSettings::from_wh(plan.page_w, plan.page_h).ok_or_else(|| anyhow!("无效页面尺寸"))?;

    for page_plan in plan.pages {
        if cancelled() {
            anyhow::bail!("cancelled");
        }
        let mut page = doc.start_page_with(settings.clone());
        {
            let mut surface = page.surface();
            for op in page_plan.ops {
                match op {
                    DrawOp::TextRun {
                        x,
                        baseline,
                        font_size,
                        face_index,
                        variations,
                        synthetic_bold,
                        skew_tan,
                        color: [r, g, b],
                        glyphs,
                        text,
                    } => {
                        let font = fonts.krilla_font(face_index, &variations)?;
                        let paint = rgb::Color::new(r, g, b);
                        surface.set_fill(Some(Fill {
                            paint: paint.into(),
                            opacity: NormalizedF32::ONE,
                            rule: FillRule::NonZero,
                        }));
                        if synthetic_bold {
                            surface.set_stroke(Some(Stroke {
                                paint: paint.into(),
                                width: font_size * 0.028,
                                line_cap: LineCap::Round,
                                line_join: LineJoin::Round,
                                ..Stroke::default()
                            }));
                        } else {
                            surface.set_stroke(None);
                        }

                        if skew_tan != 0.0 {
                            surface.push_transform(&Transform::from_translate(x, baseline));
                            surface.push_transform(&Transform::from_skew(-skew_tan, 0.0));
                            surface.draw_glyphs(
                                Point::from_xy(0.0, 0.0),
                                &glyphs,
                                font,
                                &text,
                                font_size,
                                false,
                            );
                            surface.pop();
                            surface.pop();
                        } else {
                            surface.draw_glyphs(
                                Point::from_xy(x, baseline),
                                &glyphs,
                                font,
                                &text,
                                font_size,
                                false,
                            );
                        }
                    }

                    DrawOp::Rect {
                        x,
                        y,
                        w,
                        h,
                        fill,
                        stroke,
                    } => {
                        let Some(rect) = Rect::from_xywh(x, y, w, h) else {
                            continue;
                        };
                        let mut pb = PathBuilder::new();
                        pb.push_rect(rect);
                        let path = pb.finish().expect("valid rect path");
                        surface.set_fill(fill.map(|[r, g, b]| Fill {
                            paint: rgb::Color::new(r, g, b).into(),
                            opacity: NormalizedF32::ONE,
                            rule: FillRule::NonZero,
                        }));
                        surface.set_stroke(stroke.map(|([r, g, b], width)| Stroke {
                            paint: rgb::Color::new(r, g, b).into(),
                            width,
                            ..Stroke::default()
                        }));
                        surface.draw_path(&path);
                    }

                    DrawOp::Line {
                        x1,
                        y1,
                        x2,
                        y2,
                        color: [r, g, b],
                        width,
                        dash,
                    } => {
                        let mut pb = PathBuilder::new();
                        pb.move_to(x1, y1);
                        pb.line_to(x2, y2);
                        let Some(path) = pb.finish() else {
                            continue;
                        };
                        surface.set_fill(None);
                        surface.set_stroke(Some(Stroke {
                            paint: rgb::Color::new(r, g, b).into(),
                            width,
                            dash: dash.map(|array| StrokeDash { array, offset: 0.0 }),
                            ..Stroke::default()
                        }));
                        surface.draw_path(&path);
                    }

                    DrawOp::WavyLine {
                        x,
                        y,
                        width,
                        color: [r, g, b],
                        stroke_width,
                    } => {
                        let step = 4.0_f32;
                        let count = (width / step).floor().max(1.0) as usize;
                        let mut pb = PathBuilder::new();
                        pb.move_to(x, y);
                        for i in 0..count {
                            let sx = x + i as f32 * step;
                            let ctrl_y = if i % 2 == 0 { y - 1.5 } else { y + 1.5 };
                            pb.quad_to(sx + step * 0.5, ctrl_y, sx + step, y);
                        }
                        if let Some(path) = pb.finish() {
                            surface.set_fill(None);
                            surface.set_stroke(Some(Stroke {
                                paint: rgb::Color::new(r, g, b).into(),
                                width: stroke_width,
                                line_cap: LineCap::Round,
                                ..Stroke::default()
                            }));
                            surface.draw_path(&path);
                        }
                    }

                    DrawOp::Image {
                        x,
                        y,
                        w,
                        h,
                        orientation,
                        image,
                    } => {
                        let (raw_w, raw_h) = if orientation >= 5 { (h, w) } else { (w, h) };
                        let Some(size) = Size::from_wh(raw_w, raw_h) else {
                            continue;
                        };
                        let transform = match orientation {
                            2 => Transform::from_row(-1.0, 0.0, 0.0, 1.0, x + w, y),
                            3 => Transform::from_row(-1.0, 0.0, 0.0, -1.0, x + w, y + h),
                            4 => Transform::from_row(1.0, 0.0, 0.0, -1.0, x, y + h),
                            5 => Transform::from_row(0.0, 1.0, 1.0, 0.0, x, y),
                            6 => Transform::from_row(0.0, 1.0, -1.0, 0.0, x + w, y),
                            7 => Transform::from_row(0.0, -1.0, -1.0, 0.0, x + w, y + h),
                            8 => Transform::from_row(0.0, -1.0, 1.0, 0.0, x, y + h),
                            _ => Transform::from_translate(x, y),
                        };
                        surface.push_transform(&transform);
                        surface.draw_image(image, size);
                        surface.pop();
                    }
                }
            }
            surface.finish();
        }

        for link in page_plan.links {
            let Some(rect) = Rect::from_xywh(link.x, link.y, link.w, link.h) else {
                continue;
            };
            let target = match link.target {
                LinkTarget::Uri(uri) => Target::Action(Action::Link(LinkAction::new(uri))),
                LinkTarget::DocId(id) => match plan.doc_start_pages.get(&id) {
                    Some(&target_page) => Target::Destination(Destination::Xyz(
                        XyzDestination::new(target_page, Point::from_xy(0.0, 0.0)),
                    )),
                    None => continue,
                },
            };
            page.add_annotation(Annotation::from(LinkAnnotation::new(rect, target)));
        }

        page.finish();
    }

    if !plan.outline.is_empty() {
        doc.set_outline(build_outline(plan.outline));
    }

    if cancelled() {
        anyhow::bail!("cancelled");
    }

    doc.finish()
        .map_err(|err| anyhow!("生成 PDF 失败：{err:?}"))
}

fn build_outline(entries: Vec<OutlineEntry>) -> Outline {
    let mut root = Outline::new();
    let mut stack: Vec<(u8, OutlineNode)> = Vec::new();
    for entry in entries {
        while stack.last().is_some_and(|(lvl, _)| *lvl >= entry.level) {
            let (_, node) = stack.pop().unwrap();
            if let Some((_, parent)) = stack.last_mut() {
                parent.push_child(node);
            } else {
                root.push_child(node);
            }
        }
        let dest = XyzDestination::new(entry.page, Point::from_xy(0.0, entry.y));
        stack.push((
            entry.level,
            OutlineNode::new(entry.title, dest).with_open(true),
        ));
    }
    while let Some((_, node)) = stack.pop() {
        if let Some((_, parent)) = stack.last_mut() {
            parent.push_child(node);
        } else {
            root.push_child(node);
        }
    }
    root
}
